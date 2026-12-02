from datetime import datetime, time, timedelta, timezone
from decimal import Decimal
from flask import Blueprint, request
from flask_jwt_extended import jwt_required
from sqlalchemy import func, extract
from app.extensions import db
from app.common.response import api_response, error_response
from app.common.auth import role_required, ALL_ROLES, ROLE_ADMIN, ROLE_SUPER_ADMIN
from app.common.date_ranges import parse_report_period, serialize_utc_datetime
from app.orders.models import (
    Order, OrderItem, Payment,
    STATUS_APPROVED, STATUS_PREPARING, STATUS_READY, STATUS_COMPLETED
)
from app.catalog.models import SalesChannel
from app.inventory.models import Recipe, RecipeItem, Ingredient
from app.finance.models import Expense, CashMovement

reports_bp = Blueprint("reports", __name__, url_prefix="/api/v1/reports")

VALID_REPORT_STATUSES = [STATUS_APPROVED, STATUS_PREPARING, STATUS_READY, STATUS_COMPLETED]


@reports_bp.route("/sales", methods=["GET"])
@jwt_required()
@role_required(*ALL_ROLES)
def get_sales_report():
    """
    Sales report with filters:
    - start_date (YYYY-MM-DD)
    - end_date (YYYY-MM-DD)
    - order_type (DINE_IN, TAKE_AWAY, DELIVERY)
    - channel_id
    - payment_method
    """
    start_date_str = request.args.get("start_date")
    end_date_str = request.args.get("end_date")
    order_type = request.args.get("order_type")
    channel_id = request.args.get("channel_id")
    payment_method = request.args.get("payment_method")
    cashier_id = request.args.get("cashier_id")

    query = Order.query.filter(Order.status.in_(VALID_REPORT_STATUSES))

    try:
        start_date = (
            datetime.combine(
                datetime.strptime(start_date_str, "%Y-%m-%d").date(),
                time.min,
                tzinfo=timezone.utc
            )
            if start_date_str else None
        )
        end_date = (
            datetime.combine(
                datetime.strptime(end_date_str, "%Y-%m-%d").date() + timedelta(days=1),
                time.min,
                tzinfo=timezone.utc
            )
            if end_date_str else None
        )
    except ValueError:
        return error_response("Tanggal harus menggunakan format YYYY-MM-DD", 400)
    if start_date and end_date and start_date >= end_date:
        return error_response("start_date tidak boleh setelah end_date", 400)
    if start_date:
        query = query.filter(Order.created_at >= start_date)
    if end_date:
        query = query.filter(Order.created_at < end_date)
    if order_type:
        query = query.filter_by(order_type=order_type)
    if channel_id:
        query = query.filter_by(channel_id=channel_id)
    if payment_method:
        query = query.filter(Order.payments.any(
            Payment.payment_method == payment_method.upper()
        ))
    if cashier_id:
        query = query.filter_by(created_by=cashier_id)

    orders = query.order_by(Order.created_at.desc()).all()

    total_gross = sum(o.subtotal for o in orders)
    total_discount = sum(o.discount for o in orders)
    total_order_amount = sum(o.total for o in orders)
    total_net = sum(o.total - o.platform_commission for o in orders)
    total_commission = sum(o.platform_commission for o in orders)

    orders_list = [{
        "id": o.id,
        "order_no": o.order_no,
        "source": o.source,
        "order_type": o.order_type,
        "channel_id": o.channel_id,
        "external_order_id": o.external_order_id,
        "customer_name": o.customer_name,
        "subtotal": float(o.subtotal),
        "discount": float(o.discount),
        "total": float(o.total),
        "status": o.status,
        "payment_status": o.payment_status,
        "created_at": o.created_at.isoformat() if o.created_at else None
    } for o in orders]

    return api_response({
        "summary": {
            "order_count": len(orders),
            "total_gross": float(total_gross),
            "total_discount": float(total_discount),
            "total_net": float(total_net),
            "total_order_amount": float(total_order_amount),
            "total_platform_commission": float(total_commission)
        },
        "orders": orders_list
    })


@reports_bp.route("/v3/sales-items", methods=["GET"])
@jwt_required()
@role_required(*ALL_ROLES)
def sales_items_v3():
    start_date_str = request.args.get("start_date")
    end_date_str = request.args.get("end_date")
    payment_method = request.args.get("payment_method")
    temperature_type = request.args.get("temperature_type")
    query = Order.query.filter(
        Order.deleted_at.is_(None),
        Order.status.in_(VALID_REPORT_STATUSES),
    )
    try:
        start, end = parse_report_period(
            start_date_str,
            end_date_str,
            request.args.get("start_datetime"),
            request.args.get("end_datetime"),
        )
    except ValueError as error:
        return error_response(str(error), 400)
    if start:
        query = query.filter(Order.created_at >= start)
    if end:
        query = query.filter(Order.created_at < end)
    if payment_method:
        query = query.filter(Order.payments.any(
            Payment.payment_method == payment_method.upper()
        ))
    rows = []
    hot_total = Decimal("0.00")
    iced_total = Decimal("0.00")
    cash_total = Decimal("0.00")
    qris_total = Decimal("0.00")
    for order in query.order_by(Order.created_at.desc()).all():
        paid_methods = sorted({
            payment.payment_method
            for payment in order.payments
            if payment.status == "PAID"
        })
        method = paid_methods[0] if paid_methods else "CASH"
        if method in {"TUNAI", "CASH"}:
            cash_total += order.total
        if "QRIS" in method:
            qris_total += order.total
        for item in order.items:
            if temperature_type and item.temperature_type != temperature_type.upper():
                continue
            if item.temperature_type == "HOT":
                hot_total += item.subtotal
            elif item.temperature_type == "ICED":
                iced_total += item.subtotal
            rows.append({
                "order_id": order.id,
                "tanggal": order.created_at.date().isoformat() if order.created_at else None,
                "waktu": (
                    serialize_utc_datetime(order.created_at)
                    if order.created_at else None
                ),
                "invoice": order.order_no,
                "menu": item.item_name,
                "qty": float(item.quantity),
                "harga": float(item.unit_price),
                "total": float(item.subtotal),
                "diskon": float(item.discount),
                "temperature_type": item.temperature_type,
                "payment_method": method,
                "customer_name": order.customer_name,
                "hpp": float(item.hpp_at_transaction),
            })
    return api_response({
        "items": rows,
        "total_transactions": len({row["order_id"] for row in rows}),
        "total_revenue": float(sum((Decimal(str(row["total"])) for row in rows), Decimal("0.00"))),
        "hot": float(hot_total),
        "iced": float(iced_total),
        "cash": float(cash_total),
        "qris": float(qris_total),
    })


@reports_bp.route("/cash-summary", methods=["GET"])
@jwt_required()
@role_required(*ALL_ROLES)
def get_cash_summary():
    """Summary of cash vs non-cash payments."""
    payments = Payment.query.filter_by(status="PAID").all()

    cash_total = Decimal("0.00")
    qris_total = Decimal("0.00")
    platform_total = Decimal("0.00")

    for p in payments:
        if p.payment_method == "TUNAI":
            cash_total += p.amount - p.change_amount
        elif "QRIS" in p.payment_method:
            qris_total += p.amount
        elif p.payment_method == "PLATFORM":
            platform_total += p.amount

    return api_response({
        "cash_drawer_total": float(cash_total),
        "qris_total": float(qris_total),
        "platform_total": float(platform_total),
        "grand_total": float(cash_total + qris_total + platform_total)
    })


@reports_bp.route("/charts", methods=["GET"])
@jwt_required()
@role_required(*ALL_ROLES)
def get_charts():
    """Data for sales per day, hourly distribution, top selling items, and channels."""
    # Top 5 items
    top_items = db.session.query(
        OrderItem.item_name,
        func.sum(OrderItem.quantity).label("total_qty"),
        func.sum(OrderItem.subtotal).label("total_sales")
    ).join(Order).filter(
        Order.status.in_(VALID_REPORT_STATUSES)
    ).group_by(OrderItem.item_name).order_by(func.sum(OrderItem.quantity).desc()).limit(5).all()

    top_items_data = [{
        "name": row[0],
        "quantity": float(row[1]),
        "sales": float(row[2])
    } for row in top_items]

    # Breakdown by order type
    by_type = db.session.query(
        Order.order_type,
        func.count(Order.id),
        func.sum(Order.total)
    ).filter(
        Order.status.in_(VALID_REPORT_STATUSES)
    ).group_by(Order.order_type).all()

    by_type_data = [{
        "order_type": row[0],
        "count": row[1],
        "total": float(row[2] or 0)
    } for row in by_type]

    sales_by_day = db.session.query(
        func.date(Order.created_at),
        func.sum(Order.total)
    ).filter(
        Order.status.in_(VALID_REPORT_STATUSES)
    ).group_by(func.date(Order.created_at)).order_by(func.date(Order.created_at)).all()
    sales_by_hour = db.session.query(
        extract("hour", Order.created_at),
        func.sum(Order.total)
    ).filter(
        Order.status.in_(VALID_REPORT_STATUSES)
    ).group_by(extract("hour", Order.created_at)).order_by(
        extract("hour", Order.created_at)
    ).all()
    sales_by_channel = db.session.query(
        Order.channel_id,
        SalesChannel.name,
        func.count(Order.id),
        func.sum(Order.total),
        func.sum(Order.platform_commission)
    ).outerjoin(
        SalesChannel,
        Order.channel_id == SalesChannel.id
    ).filter(
        Order.status.in_(VALID_REPORT_STATUSES)
    ).group_by(
        Order.channel_id,
        SalesChannel.name
    ).all()

    return api_response({
        "top_selling_menus": top_items_data,
        "sales_by_order_type": by_type_data,
        "sales_by_day": [{
            "date": row[0],
            "total": float(row[1] or 0)
        } for row in sales_by_day],
        "sales_by_hour": [{
            "hour": int(row[0]),
            "total": float(row[1] or 0)
        } for row in sales_by_hour],
        "sales_by_channel": [{
            "channel_id": row[0],
            "channel_name": row[1],
            "count": row[2],
            "gross_total": float(row[3] or 0),
            "commission": float(row[4] or 0),
            "net_total": float((row[3] or 0) - (row[4] or 0))
        } for row in sales_by_channel]
    })


@reports_bp.route("/profit", methods=["GET"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def get_profit_report():
    """
    Gross profit calculation = Total Net Sales - Total COGS (HPP from recipes).
    Restricted to Admin/Owner and Super Admin. Kasir cannot access this.
    """
    orders = Order.query.filter(Order.status.in_(VALID_REPORT_STATUSES)).all()
    total_sales = sum(o.total for o in orders)

    total_cogs = Decimal("0.00")
    for order in orders:
        for item in order.items:
            recipe = Recipe.query_active().filter_by(menu_id=item.menu_id, variant_id=item.variant_id).first()
            if not recipe and item.variant_id:
                recipe = Recipe.query_active().filter_by(menu_id=item.menu_id, variant_id=None).first()

            if recipe:
                for r_item in recipe.items:
                    ing = r_item.ingredient
                    if ing:
                        item_cogs = r_item.quantity * ing.last_purchase_price * item.quantity
                        total_cogs += item_cogs

    gross_profit = total_sales - total_cogs
    margin_percent = (gross_profit / total_sales * 100) if total_sales > Decimal("0") else Decimal("0")

    return api_response({
        "total_revenue": float(total_sales),
        "total_cogs": float(total_cogs),
        "gross_profit": float(gross_profit),
        "margin_percentage": float(margin_percent)
    })


def _report_period_query(query, start_date_str, end_date_str):
    try:
        start, end = parse_report_period(
            start_date_str,
            end_date_str,
            request.args.get("start_datetime"),
            request.args.get("end_datetime"),
        )
    except ValueError as error:
        return None, str(error)
    if start:
        query = query.filter(Order.created_at >= start)
    if end:
        query = query.filter(Order.created_at < end)
    return query, None


@reports_bp.route("/v3/sales-summary", methods=["GET"])
@jwt_required()
@role_required(*ALL_ROLES)
def sales_summary_v3():
    payment_method = request.args.get("payment_method")
    temperature_type = request.args.get("temperature_type")
    query = Order.query.filter(
        Order.deleted_at.is_(None),
        Order.status.in_(VALID_REPORT_STATUSES),
    )
    query, error = _report_period_query(
        query,
        request.args.get("start_date"),
        request.args.get("end_date"),
    )
    if error:
        return error_response(error, 400)
    if payment_method:
        query = query.filter(Order.payments.any(
            Payment.payment_method == payment_method.upper()
        ))
    orders = query.all()
    total_sales = sum((order.total for order in orders), Decimal("0.00"))
    total_items = Decimal("0.00")
    total_hpp = Decimal("0.00")
    hot_sales = Decimal("0.00")
    iced_sales = Decimal("0.00")
    hot_items = Decimal("0.00")
    iced_items = Decimal("0.00")
    menu_totals = {}
    menu_quantities = {}
    customer_totals = {}
    for order in orders:
        customer_key = " ".join((order.customer_name or "").strip().lower().split())
        if customer_key:
            customer_totals[customer_key] = customer_totals.get(customer_key, Decimal("0.00")) + order.total
        for item in order.items:
            if temperature_type and item.temperature_type != temperature_type.upper():
                continue
            quantity = item.quantity
            total_items += quantity
            total_hpp += item.hpp_at_transaction * quantity
            item_sales = item.subtotal
            menu_totals[item.item_name] = menu_totals.get(item.item_name, Decimal("0.00")) + item_sales
            menu_quantities[item.item_name] = menu_quantities.get(
                item.item_name, Decimal("0.00")
            ) + quantity
            if item.temperature_type == "HOT":
                hot_items += quantity
                hot_sales += item_sales
            elif item.temperature_type == "ICED":
                iced_items += quantity
                iced_sales += item_sales
    top_menus = [
        {
            "name": name,
            "sales": float(sales),
            "quantity": float(menu_quantities[name]),
        }
        for name, sales in sorted(
            menu_totals.items(),
            key=lambda entry: entry[1],
            reverse=True,
        )[:10]
    ]
    top_customers = [
        {"name": name.title(), "total": float(total)}
        for name, total in sorted(
            customer_totals.items(),
            key=lambda entry: entry[1],
            reverse=True,
        )[:10]
    ]
    transaction_count = len(orders)
    start_date = datetime.strptime(request.args["start_date"], "%Y-%m-%d").date() if request.args.get("start_date") else datetime.now(timezone.utc).date()
    end_date = datetime.strptime(request.args["end_date"], "%Y-%m-%d").date() if request.args.get("end_date") else start_date
    day_count = max((end_date - start_date).days + 1, 1)
    return api_response({
        "total_transactions": transaction_count,
        "total_items": float(total_items),
        "total_sales": float(total_sales),
        "average_transaction": float(total_sales / transaction_count) if transaction_count else 0.0,
        "average_per_day": float(total_sales / day_count),
        "hot": {"total": float(hot_sales), "items": float(hot_items)},
        "iced": {"total": float(iced_sales), "items": float(iced_items)},
        "total_hpp": float(total_hpp),
        "top_menus": top_menus,
        "top_customers": top_customers,
    })

