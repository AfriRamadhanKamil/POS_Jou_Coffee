import hashlib
import uuid
from decimal import Decimal, InvalidOperation
from datetime import datetime, timezone
from flask import Blueprint, request
from flask_jwt_extended import jwt_required, get_jwt_identity
from sqlalchemy.exc import IntegrityError
from app.extensions import db
from app.common.response import api_response, error_response
from app.common.auth import role_required, ROLE_ADMIN, ROLE_SUPER_ADMIN, ALL_ROLES
from app.common.auth import verify_password
from app.auth.models import User
from app.inventory.models import (
    Unit, Ingredient, IngredientPackage, StockAddition, Recipe, RecipeItem, StockMovement,
    StockBalance, Purchase, PurchaseItem, StockOpname, StockOpnameItem
)
from app.inventory.services import (
    InsufficientStockError, record_stock_movement, calculate_recipe_cogs
)
from app.catalog.models import Menu

inventory_bp = Blueprint("inventory", __name__, url_prefix="/api/v1")


def _idempotency_key(data):
    key = data.get("idempotency_key")
    if not isinstance(key, str) or not key.strip() or len(key.strip()) > 64:
        return None
    return key.strip()


def _movement_key(*parts):
    return hashlib.sha256(":".join(parts).encode("utf-8")).hexdigest()


@inventory_bp.route("/units", methods=["GET"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def list_units():
    units = Unit.query_active().order_by(Unit.name).all()
    return api_response([{
        "id": unit.id,
        "name": unit.name,
        "symbol": unit.symbol
    } for unit in units])


@inventory_bp.route("/units", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def create_unit():
    data = request.get_json() or {}
    name = data.get("name", "")
    symbol = data.get("symbol", "")
    if not isinstance(name, str) or not isinstance(symbol, str):
        return error_response("Nama dan simbol satuan tidak valid", 400)
    name = name.strip()
    symbol = symbol.strip()
    if not name or not symbol:
        return error_response("Nama dan simbol satuan wajib diisi", 400)
    if Unit.query_active().filter(db.func.lower(Unit.symbol) == symbol.lower()).first():
        return error_response("Simbol satuan sudah tersedia", 409)

    unit = Unit(name=name, symbol=symbol)
    db.session.add(unit)
    db.session.commit()
    return api_response({
        "id": unit.id,
        "name": unit.name,
        "symbol": unit.symbol
    }, "Satuan dibuat", 201)


@inventory_bp.route("/units/<unit_id>", methods=["PATCH"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def update_unit(unit_id):
    unit = Unit.query_active().filter_by(id=unit_id).first()
    if not unit:
        return error_response("Satuan tidak ditemukan", 404)

    data = request.get_json() or {}
    name = data.get("name", unit.name)
    symbol = data.get("symbol", unit.symbol)
    if not isinstance(name, str) or not isinstance(symbol, str):
        return error_response("Nama dan simbol satuan tidak valid", 400)
    name = name.strip()
    symbol = symbol.strip()
    if not name or not symbol:
        return error_response("Nama dan simbol satuan wajib diisi", 400)
    duplicate = Unit.query_active().filter(
        db.func.lower(Unit.symbol) == symbol.lower(),
        Unit.id != unit.id
    ).first()
    if duplicate:
        return error_response("Simbol satuan sudah tersedia", 409)

    unit.name = name
    unit.symbol = symbol
    db.session.commit()
    return api_response({"id": unit.id, "name": unit.name, "symbol": unit.symbol}, "Satuan diperbarui")


@inventory_bp.route("/units/<unit_id>", methods=["DELETE"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def delete_unit(unit_id):
    unit = Unit.query_active().filter_by(id=unit_id).first()
    if not unit:
        return error_response("Satuan tidak ditemukan", 404)
    if Ingredient.query_active().filter_by(unit_id=unit.id).first():
        return error_response("Satuan masih digunakan oleh bahan baku", 409)
    unit.soft_delete()
    db.session.commit()
    return api_response(None, "Satuan dihapus")


# ==================== INGREDIENTS ====================

@inventory_bp.route("/ingredients", methods=["GET"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def list_ingredients():
    ingredients = Ingredient.query_active().filter_by(is_active=True).all()
    result = [{
        "id": ing.id,
        "name": ing.name,
        "unit_id": ing.unit_id,
        "unit_symbol": ing.unit.symbol if ing.unit else None,
        "is_active": ing.is_active,
        "min_stock": float(ing.min_stock),
        "current_stock": (
            float(ing.balance.current_stock)
            if ing.balance and ing.balance.deleted_at is None
            else 0.0
        ),
        "last_purchase_price": float(ing.last_purchase_price),
        "is_low_stock": (
            ing.balance.current_stock <= ing.min_stock
            if ing.balance and ing.balance.deleted_at is None
            else True
        )
    } for ing in ingredients]
    return api_response(result)


@inventory_bp.route("/inventory/stock-balances", methods=["GET"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def list_stock_balances():
    ingredients = Ingredient.query_active().order_by(Ingredient.name).all()
    return api_response([{
        "ingredient_id": ingredient.id,
        "ingredient_name": ingredient.name,
        "unit": ingredient.unit.symbol if ingredient.unit else None,
        "last_purchase_price": float(ingredient.last_purchase_price),
        "current_stock": (
            float(ingredient.balance.current_stock)
            if ingredient.balance and ingredient.balance.deleted_at is None
            else 0.0
        ),
        "min_stock": float(ingredient.min_stock),
        "is_low_stock": (
            ingredient.balance.current_stock <= ingredient.min_stock
            if ingredient.balance and ingredient.balance.deleted_at is None
            else True
        )
    } for ingredient in ingredients
        if not ingredient.balance or ingredient.balance.deleted_at is None])


@inventory_bp.route(
    "/inventory/stock-balances/<ingredient_id>",
    methods=["DELETE"]
)
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def delete_stock_balance(ingredient_id):
    ingredient = Ingredient.query_active().filter_by(id=ingredient_id).first()
    if not ingredient:
        return error_response("Data stok tidak ditemukan", 404)

    balance = StockBalance.query.filter_by(
        ingredient_id=ingredient.id
    ).first()
    if balance and balance.deleted_at is not None:
        return error_response("Data stok tidak ditemukan", 404)
    if not balance:
        balance = StockBalance(
            ingredient_id=ingredient.id,
            current_stock=Decimal("0.0000")
        )
        db.session.add(balance)
        db.session.flush()

    if balance.current_stock != 0:
        record_stock_movement(
            ingredient_id=ingredient.id,
            movement_type="KOREKSI",
            quantity=-balance.current_stock,
            reference_type="STOCK_ROW_DELETE",
            reference_id=ingredient.id,
            notes="Hapus baris stok",
            idempotency_key=_movement_key(
                "stock-row-delete",
                ingredient.id,
                uuid.uuid4().hex
            ),
            created_by=get_jwt_identity()
        )
    balance.soft_delete()
    db.session.commit()
    return api_response(None, "Baris stok berhasil dihapus")


@inventory_bp.route("/ingredients", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def create_ingredient():
    data = request.get_json() or {}
    name = str(data.get("name", "")).strip()
    unit_id = data.get("unit_id")
    try:
        min_stock = Decimal(str(data.get("min_stock", 0)))
        last_price = Decimal(str(data.get("last_purchase_price", 0)))
    except (InvalidOperation, TypeError, ValueError):
        return error_response("Stok minimum atau harga beli tidak valid", 400)

    if not name or not unit_id:
        return error_response("Nama dan unit wajib diisi", 400)
    if not min_stock.is_finite() or min_stock < 0 or not last_price.is_finite() or last_price < 0:
        return error_response("Stok minimum dan harga beli tidak boleh negatif", 400)
    if not Unit.query_active().filter_by(id=unit_id).first():
        return error_response("Satuan tidak ditemukan", 404)
    if Ingredient.query_active().filter(db.func.lower(Ingredient.name) == name.lower()).first():
        return error_response("Nama bahan baku sudah tersedia", 409)

    ingredient = Ingredient(
        name=name,
        unit_id=unit_id,
        min_stock=min_stock,
        last_purchase_price=last_price,
        is_active=True
    )
    db.session.add(ingredient)
    db.session.flush()

    # Initial balance entry
    balance = StockBalance(ingredient_id=ingredient.id, current_stock=Decimal("0.0000"))
    db.session.add(balance)

    db.session.commit()
    return api_response({"id": ingredient.id, "name": ingredient.name}, "Bahan baku dibuat", 201)


@inventory_bp.route("/ingredients/<ingredient_id>", methods=["PATCH"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def update_ingredient(ingredient_id):
    ingredient = Ingredient.query_active().filter_by(id=ingredient_id).first()
    if not ingredient:
        return error_response("Bahan baku tidak ditemukan", 404)

    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error_response("Data bahan baku tidak valid", 400)

    if "name" in data:
        name = data["name"]
        if not isinstance(name, str) or not name.strip():
            return error_response("Nama bahan baku wajib diisi", 400)
        duplicate = Ingredient.query_active().filter(
            db.func.lower(Ingredient.name) == name.strip().lower(),
            Ingredient.id != ingredient.id
        ).first()
        if duplicate:
            return error_response("Nama bahan baku sudah tersedia", 409)
        ingredient.name = name.strip()

    if "min_stock" in data:
        try:
            min_stock = Decimal(str(data["min_stock"]))
        except (InvalidOperation, TypeError, ValueError):
            return error_response("Stok minimum tidak valid", 400)
        if not min_stock.is_finite() or min_stock < 0:
            return error_response("Stok minimum tidak boleh negatif", 400)
        ingredient.min_stock = min_stock

    if "last_purchase_price" in data:
        try:
            last_purchase_price = Decimal(str(data["last_purchase_price"]))
        except (InvalidOperation, TypeError, ValueError):
            return error_response("Harga beli tidak valid", 400)
        if not last_purchase_price.is_finite() or last_purchase_price < 0:
            return error_response("Harga beli tidak boleh negatif", 400)
        ingredient.last_purchase_price = last_purchase_price

    if not data.keys() & {"name", "min_stock", "last_purchase_price"}:
        return error_response("Tidak ada data bahan baku untuk diperbarui", 400)

    db.session.commit()
    return api_response(
        {"id": ingredient.id, "name": ingredient.name},
        "Bahan baku diperbarui"
    )


@inventory_bp.route("/ingredients/<ingredient_id>", methods=["DELETE"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def delete_ingredient(ingredient_id):
    ingredient = Ingredient.query_active().filter_by(id=ingredient_id).first()
    if not ingredient:
        return error_response("Bahan baku tidak ditemukan", 404)

    active_recipe = Recipe.query_active().join(RecipeItem).filter(
        RecipeItem.ingredient_id == ingredient.id
    ).first()
    if active_recipe:
        return error_response(
            "Bahan baku masih digunakan dalam resep aktif",
            409
        )
    if ingredient.balance and ingredient.balance.current_stock != 0:
        return error_response(
            "Saldo stok harus 0 sebelum bahan baku dihapus",
            409
        )

    for package in IngredientPackage.query_active().filter_by(
        ingredient_id=ingredient.id
    ).all():
        package.soft_delete()
    ingredient.soft_delete()
    db.session.commit()
    return api_response(None, "Bahan baku berhasil dihapus")


@inventory_bp.route("/ingredient-packages", methods=["GET"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def list_ingredient_packages():
    packages = IngredientPackage.query_active().order_by(IngredientPackage.created_at.desc()).all()
    return api_response([{
        "id": package.id,
        "ingredient_id": package.ingredient_id,
        "ingredient_name": package.ingredient.name if getattr(package, "ingredient", None) else None,
        "package_name": package.package_name,
        "package_size": float(package.package_size),
        "unit_symbol": package.unit_symbol,
        "package_price": float(package.package_price),
        "unit_price": float(package.unit_price),
        "pushed_to_stock": package.pushed_to_stock,
    } for package in packages])


@inventory_bp.route("/ingredient-packages", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def create_ingredient_package():
    data = request.get_json(silent=True) or {}
    ingredient_id = str(data.get("ingredient_id", "")).strip()
    package_name = str(data.get("package_name", "")).strip()
    unit_symbol = str(data.get("unit_symbol", "")).lower()
    try:
        package_size = Decimal(str(data.get("package_size", 0)))
        package_price = Decimal(str(data.get("package_price", 0)))
    except (InvalidOperation, TypeError, ValueError):
        return error_response("Isi kemasan atau harga kemasan tidak valid", 400)
    if unit_symbol not in {"g", "ml", "pcs", "paket"}:
        return error_response("Satuan isi harus gram, ml, pcs, atau Paket", 400)
    if not ingredient_id or not package_name:
        return error_response("Nama bahan dan nama kemasan wajib diisi", 400)
    if not package_size.is_finite() or package_size <= 0 or not package_price.is_finite() or package_price < 0:
        return error_response("Isi kemasan dan harga kemasan tidak valid", 400)
    ingredient = Ingredient.query_active().filter_by(id=ingredient_id).first()
    if not ingredient:
        return error_response("Bahan baku tidak ditemukan", 404)
    unit_price = package_price / package_size
    package = IngredientPackage(
        ingredient_id=ingredient.id,
        package_name=package_name,
        package_size=package_size,
        unit_symbol=unit_symbol,
        package_price=package_price,
        unit_price=unit_price,
    )
    ingredient.last_purchase_price = unit_price
    db.session.add(package)
    db.session.commit()
    return api_response({
        "id": package.id,
        "unit_price": float(unit_price),
    }, "Kemasan bahan baku dibuat", 201)


@inventory_bp.route("/ingredient-packages/<package_id>/push", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def push_ingredient_package(package_id):
    package = IngredientPackage.query_active().filter_by(id=package_id).first()
    if not package:
        return error_response("Kemasan bahan baku tidak ditemukan", 404)
    if package.pushed_to_stock:
        return api_response({"id": package.id, "pushed": True}, "Kemasan sudah dipush ke stok")
    package.pushed_to_stock = True
    record_stock_movement(
        ingredient_id=package.ingredient_id,
        movement_type="MASUK",
        quantity=package.package_size,
        reference_type="PACKAGE_PUSH",
        reference_id=package.id,
        notes=f"Push kemasan {package.package_name}",
        idempotency_key=_movement_key("package-push", package.id),
        created_by=get_jwt_identity(),
    )
    db.session.commit()
    return api_response({"id": package.id, "pushed": True}, "Kemasan dipush ke stok")


@inventory_bp.route("/stock/add", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def add_stock_v3():
    data = request.get_json(silent=True) or {}
    ingredient_id = str(data.get("ingredient_id", "")).strip()
    package_id = str(data.get("package_id", "")).strip()
    idempotency_key = _idempotency_key(data)
    if not idempotency_key:
        return error_response("idempotency_key wajib diisi", 400)
    prior = StockAddition.query.filter_by(idempotency_key=idempotency_key).first()
    if prior:
        return api_response({"id": prior.id}, "Tambah stok sudah dicatat (idempotent)")
    package = None
    if package_id:
        package = IngredientPackage.query_active().filter_by(id=package_id).first()
        if not package:
            return error_response("Kemasan tidak ditemukan", 404)
        ingredient_id = package.ingredient_id
    ingredient = Ingredient.query_active().filter_by(id=ingredient_id).first()
    if not ingredient:
        return error_response("Bahan baku tidak ditemukan", 404)

    if not package:
        try:
            package_size = Decimal(str(data.get("package_size", 0)))
        except (InvalidOperation, TypeError, ValueError):
            return error_response("Isi kemasan tidak valid", 400)
        if not package_size.is_finite() or package_size <= 0:
            return error_response("Isi kemasan tidak valid", 400)

        unit_symbol = str(
            data.get("unit_symbol")
            or (ingredient.unit.symbol if ingredient.unit else "")
        ).lower()
        if not unit_symbol:
            return error_response("Satuan bahan baku tidak ditemukan", 400)
        package_name = str(data.get("package_name", "")).strip()
        if data.get("package_price") is None:
            unit_price = Decimal(str(ingredient.last_purchase_price))
            package_price = package_size * unit_price
        else:
            try:
                package_price = Decimal(str(data["package_price"]))
            except (InvalidOperation, TypeError, ValueError):
                return error_response("Harga kemasan tidak valid", 400)
            if not package_price.is_finite() or package_price < 0:
                return error_response("Harga kemasan tidak valid", 400)
            unit_price = package_price / package_size
        if not package_name:
            size_label = format(package_size.normalize(), "f")
            package_name = f"Isi {size_label} {unit_symbol}"
        package = IngredientPackage(
            ingredient_id=ingredient_id,
            package_name=package_name,
            package_size=package_size,
            unit_symbol=unit_symbol,
            package_price=package_price,
            unit_price=unit_price,
            pushed_to_stock=True,
        )
        db.session.add(package)
        db.session.flush()
    addition = StockAddition(
        ingredient_id=ingredient.id,
        package_id=package.id,
        package_name=package.package_name,
        package_size=package.package_size,
        unit_symbol=package.unit_symbol,
        package_price=package.package_price,
        unit_price=package.unit_price,
        idempotency_key=idempotency_key,
        created_by=get_jwt_identity(),
    )
    db.session.add(addition)
    record_stock_movement(
        ingredient_id=ingredient.id,
        movement_type="MASUK",
        quantity=package.package_size,
        reference_type="STOCK_ADDITION",
        reference_id=addition.id,
        notes=f"Tambah stok kemasan {package.package_name}",
        idempotency_key=_movement_key("stock-add", idempotency_key),
        created_by=get_jwt_identity(),
    )
    db.session.commit()
    return api_response({"id": addition.id}, "Stok berhasil ditambah", 201)


@inventory_bp.route("/stock/reset", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def reset_stock_v3():
    data = request.get_json(silent=True) or {}
    pin = str(data.get("admin_pin", "")).strip()
    if not pin:
        return error_response("PIN Admin wajib diisi", 400)
    idempotency_key = _idempotency_key(data)
    if not idempotency_key:
        return error_response("idempotency_key wajib diisi", 400)
    user = db.session.get(User, get_jwt_identity())
    if not user or not user.pin_hash or not verify_password(user.pin_hash, pin):
        return error_response("PIN Admin tidak valid", 401)
    prior = StockMovement.query.filter_by(idempotency_key=_movement_key("stock-reset", idempotency_key)).first()
    if prior:
        return api_response({"reset": True}, "Reset stok sudah diproses (idempotent)")
    ingredient_id = data.get("ingredient_id")
    ingredients = (
        [Ingredient.query_active().filter_by(id=ingredient_id).first()]
        if ingredient_id else
        Ingredient.query_active().all()
    )
    for ingredient in ingredients:
        if not ingredient or not ingredient.balance:
            continue
        current = ingredient.balance.current_stock
        if current == 0:
            continue
        record_stock_movement(
            ingredient_id=ingredient.id,
            movement_type="KOREKSI",
            quantity=-current,
            reference_type="STOCK_RESET",
            reference_id=idempotency_key,
            notes="Reset Stok",
            idempotency_key=_movement_key("stock-reset", idempotency_key, ingredient.id),
            created_by=get_jwt_identity(),
        )
    db.session.commit()
    return api_response({"reset": True}, "Stok berhasil direset")


# ==================== RECIPES (BOM) ====================

@inventory_bp.route("/recipes/guide", methods=["GET"])
@jwt_required()
@role_required(*ALL_ROLES)
def list_recipe_guide():
    recipes = Recipe.query_active().all()
    result = []
    for recipe in recipes:
        menu = recipe.menu
        if not menu or menu.deleted_at is not None or not menu.is_active:
            continue
        items = [{
            "ingredient_id": item.ingredient_id,
            "ingredient_name": item.ingredient.name,
            "quantity": float(item.quantity),
            "unit_symbol": item.ingredient.unit.symbol
                if item.ingredient.unit else None,
        } for item in recipe.items
            if item.ingredient
            and item.ingredient.deleted_at is None
            and item.ingredient.is_active]
        result.append({
            "id": recipe.id,
            "menu_name": menu.name,
            "variant_name": recipe.variant.name
                if recipe.variant and recipe.variant.deleted_at is None
                else None,
            "temperature_type": recipe.temperature_type,
            "items": items,
        })
    return api_response(result)


@inventory_bp.route("/recipes", methods=["GET"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def list_recipes():
    recipes = Recipe.query_active().all()
    result = [{
        "id": r.id,
        "menu_id": r.menu_id,
        "menu_name": r.menu.name if r.menu else None,
        "variant_id": r.variant_id,
        "variant_name": r.variant.name if r.variant else None,
        "temperature_type": r.temperature_type,
        "cogs": float(calculate_recipe_cogs(r)),
        "items": [{
            "ingredient_id": item.ingredient_id,
            "ingredient_name": item.ingredient.name if item.ingredient else None,
            "quantity": float(item.quantity),
            "unit": item.ingredient.unit.symbol if (item.ingredient and item.ingredient.unit) else None
        } for item in r.items]
    } for r in recipes]
    return api_response(result)


@inventory_bp.route("/recipes", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def create_or_update_recipe():
    data = request.get_json() or {}
    menu_id = data.get("menu_id")
    variant_id = data.get("variant_id")
    temperature_type = str(data.get("temperature_type", "UMUM")).upper()
    items = data.get("items", [])

    if not menu_id or not items:
        return error_response("Menu dan daftar bahan resep wajib diisi", 400)
    if temperature_type not in {"UMUM", "HOT_ONLY", "ICED_ONLY"}:
        return error_response("Tipe resep tidak valid", 400)
    menu = Menu.query_active().filter_by(id=menu_id).first()
    if not menu:
        return error_response("Menu tidak ditemukan", 404)
    if menu.temperature_type == "HOT_ONLY" and temperature_type == "ICED_ONLY":
        return error_response("Menu Hot Only tidak boleh punya resep Iced Only", 400)
    if menu.temperature_type == "ICED_ONLY" and temperature_type == "HOT_ONLY":
        return error_response("Menu Iced Only tidak boleh punya resep Hot Only", 400)

    # Check if recipe already exists for this menu + variant
    recipe = Recipe.query_active().filter_by(
        menu_id=menu_id,
        variant_id=variant_id,
        temperature_type=temperature_type,
    ).first()
    if not recipe:
        recipe = Recipe(
            menu_id=menu_id,
            variant_id=variant_id,
            temperature_type=temperature_type,
            notes=data.get("notes"),
        )
        db.session.add(recipe)
        db.session.flush()
    else:
        # Clear existing items
        RecipeItem.query.filter_by(recipe_id=recipe.id).delete()

    for item in items:
        r_item = RecipeItem(
            recipe_id=recipe.id,
            ingredient_id=item["ingredient_id"],
            quantity=Decimal(str(item["quantity"]))
        )
        db.session.add(r_item)

    db.session.commit()
    return api_response({"id": recipe.id, "cogs": float(calculate_recipe_cogs(recipe))}, "Resep disimpan", 200)


@inventory_bp.route("/recipes/<recipe_id>", methods=["DELETE"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def delete_recipe(recipe_id):
    recipe = Recipe.query_active().filter_by(id=recipe_id).first()
    if not recipe:
        return error_response("Resep tidak ditemukan", 404)

    recipe.soft_delete()
    db.session.commit()
    return api_response(None, "Resep berhasil dihapus")


# ==================== STOCK MOVEMENTS (ADJUSTMENT / WASTE) ====================

@inventory_bp.route("/stock/movements", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def create_stock_movement():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error_response("Request pergerakan stok harus berupa objek JSON", 400)
    ingredient_id = data.get("ingredient_id")
    movement_type = data.get("type", "ADJUSTMENT")
    if not isinstance(movement_type, str):
        return error_response("Jenis pergerakan stok tidak valid", 400)
    movement_type = movement_type.upper()
    try:
        quantity = Decimal(str(data.get("quantity", 0)))
    except (InvalidOperation, TypeError, ValueError):
        return error_response("Jumlah stok tidak valid", 400)
    notes = data.get("notes")
    idempotency_key = _idempotency_key(data)

    if not idempotency_key:
        return error_response("idempotency_key wajib diisi (maksimal 64 karakter)", 400)
    if not ingredient_id or not quantity.is_finite() or quantity == Decimal("0"):
        return error_response("Bahan baku dan jumlah tidak boleh kosong atau 0", 400)
    if movement_type not in {"ADJUSTMENT", "WASTE"}:
        return error_response("Jenis pergerakan stok tidak valid", 400)
    if movement_type == "WASTE" and quantity > 0:
        return error_response("Jumlah waste harus negatif", 400)
    if notes is not None and not isinstance(notes, str):
        return error_response("Catatan pergerakan stok tidak valid", 400)
    if not Ingredient.query_active().filter_by(id=ingredient_id).first():
        return error_response("Bahan baku tidak ditemukan", 404)

    prior = StockMovement.query.filter_by(
        idempotency_key=idempotency_key
    ).first()
    if prior:
        if (
            prior.ingredient_id != ingredient_id
            or prior.type != movement_type
            or prior.quantity != quantity
            or prior.notes != notes
        ):
            return error_response("idempotency_key sudah digunakan untuk perubahan stok lain", 409)
        return api_response({
            "id": prior.id,
            "balance_after": float(prior.balance_after)
        }, "Pergerakan stok sudah dicatat (idempotent)")

    try:
        movement = record_stock_movement(
            ingredient_id=ingredient_id,
            movement_type=movement_type,
            quantity=quantity,
            reference_type="MANUAL",
            notes=notes,
            idempotency_key=idempotency_key,
            created_by=get_jwt_identity()
        )
        db.session.commit()
    except InsufficientStockError as error:
        db.session.rollback()
        return error_response(str(error), 409)
    except IntegrityError:
        db.session.rollback()
        prior = StockMovement.query.filter_by(
            idempotency_key=idempotency_key
        ).first()
        if not prior:
            raise
        if (
            prior.ingredient_id != ingredient_id
            or prior.type != movement_type
            or prior.quantity != quantity
            or prior.notes != notes
        ):
            return error_response("idempotency_key sudah digunakan untuk perubahan stok lain", 409)
        return api_response({
            "id": prior.id,
            "balance_after": float(prior.balance_after)
        }, "Pergerakan stok sudah dicatat (idempotent)")
    return api_response({
        "id": movement.id,
        "balance_after": float(movement.balance_after)
    }, "Pergerakan stok dicatat")


# ==================== STOCK OPNAME ====================

@inventory_bp.route("/stock/opname", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def record_opname():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error_response("Request opname harus berupa objek JSON", 400)
    items = data.get("items", [])
    notes = data.get("notes")
    idempotency_key = _idempotency_key(data)

    if not idempotency_key:
        return error_response("idempotency_key wajib diisi (maksimal 64 karakter)", 400)
    if not isinstance(items, list) or not items:
        return error_response("Item opname wajib diisi", 400)
    if notes is not None and not isinstance(notes, str):
        return error_response("Catatan opname tidak valid", 400)

    prior = StockOpname.query.filter_by(
        idempotency_key=idempotency_key
    ).first()
    if prior:
        return api_response(
            {"id": prior.id, "opname_no": prior.opname_no},
            "Stok opname sudah dicatat (idempotent)"
        )

    normalized_items = []
    seen_ingredients = set()
    for item in items:
        if not isinstance(item, dict):
            return error_response("Format item opname tidak valid", 400)
        ingredient_id = item.get("ingredient_id")
        try:
            actual_qty = Decimal(str(item.get("actual_stock")))
        except (InvalidOperation, TypeError, ValueError):
            return error_response("Jumlah stok opname tidak valid", 400)
        if not ingredient_id or not actual_qty.is_finite() or actual_qty < 0:
            return error_response("Bahan baku dan stok aktual tidak valid", 400)
        if ingredient_id in seen_ingredients:
            return error_response("Bahan baku tidak boleh dicatat dua kali dalam satu opname", 400)
        if not Ingredient.query_active().filter_by(id=ingredient_id).first():
            return error_response("Bahan baku tidak ditemukan", 404)
        seen_ingredients.add(ingredient_id)
        normalized_items.append((ingredient_id, actual_qty))

    opname_no = (
        f"OPN-{datetime.now(timezone.utc).strftime('%Y%m%d%H%M%S')}-"
        f"{uuid.uuid4().hex[:8]}"
    )
    opname = StockOpname(
        opname_no=opname_no,
        notes=notes,
        idempotency_key=idempotency_key,
        created_by=get_jwt_identity()
    )
    db.session.add(opname)
    db.session.flush()

    for ing_id, actual_qty in normalized_items:
        balance = StockBalance.query.filter_by(ingredient_id=ing_id).first()
        system_qty = balance.current_stock if balance else Decimal("0.0000")
        diff = actual_qty - system_qty

        op_item = StockOpnameItem(
            opname_id=opname.id,
            ingredient_id=ing_id,
            system_stock=system_qty,
            actual_stock=actual_qty,
            difference=diff
        )
        db.session.add(op_item)

        # Record adjustment movement for the difference
        if diff != Decimal("0"):
            record_stock_movement(
                ingredient_id=ing_id,
                movement_type="OPNAME",
                quantity=diff,
                reference_type="OPNAME",
                reference_id=opname.id,
                notes=f"Penyesuaian Opname #{opname.opname_no}",
                idempotency_key=_movement_key("opname", opname.id, ing_id),
                created_by=get_jwt_identity()
            )

    db.session.commit()
    return api_response({"id": opname.id, "opname_no": opname.opname_no}, "Stok opname selesai")


# ==================== PURCHASES ====================

@inventory_bp.route("/purchases", methods=["POST"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def create_purchase():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error_response("Request pembelian harus berupa objek JSON", 400)
    items = data.get("items", [])
    idempotency_key = _idempotency_key(data)

    if not idempotency_key:
        return error_response("idempotency_key wajib diisi (maksimal 64 karakter)", 400)
    if not isinstance(items, list) or not items:
        return error_response("Item pembelian wajib diisi", 400)
    prior = Purchase.query.filter_by(
        idempotency_key=idempotency_key
    ).first()
    if prior:
        return api_response(
            {"id": prior.id, "total_amount": float(prior.total_amount)},
            "Pembelian sudah dicatat (idempotent)"
        )

    normalized_items = []
    total_amount = Decimal("0.00")
    for item in items:
        if not isinstance(item, dict):
            return error_response("Format item pembelian tidak valid", 400)
        try:
            ingredient_id = item.get("ingredient_id")
            qty = Decimal(str(item.get("quantity")))
            unit_price = Decimal(str(item.get("unit_price")))
        except (InvalidOperation, TypeError, ValueError):
            return error_response("Kuantitas atau harga pembelian tidak valid", 400)
        if not ingredient_id or not qty.is_finite() or qty <= 0 or not unit_price.is_finite() or unit_price < 0:
            return error_response("Bahan, kuantitas positif, dan harga valid wajib diisi", 400)
        ingredient = Ingredient.query_active().filter_by(id=ingredient_id).first()
        if not ingredient:
            return error_response("Bahan baku tidak ditemukan", 404)
        subtotal = qty * unit_price
        total_amount += subtotal
        normalized_items.append((ingredient, qty, unit_price, subtotal))

    purchase = Purchase(
        invoice_no=data.get("invoice_no"),
        supplier_name=data.get("supplier_name"),
        total_amount=total_amount,
        notes=data.get("notes"),
        idempotency_key=idempotency_key,
        created_by=get_jwt_identity()
    )
    db.session.add(purchase)
    db.session.flush()

    for ingredient, qty, unit_price, subtotal in normalized_items:
        p_item = PurchaseItem(
            purchase_id=purchase.id,
            ingredient_id=ingredient.id,
            quantity=qty,
            unit_price=unit_price,
            subtotal=subtotal
        )
        db.session.add(p_item)
        db.session.flush()

        # Update last purchase price in ingredient
        ingredient.last_purchase_price = unit_price

        # Add stock movement
        record_stock_movement(
            ingredient_id=ingredient.id,
            movement_type="PURCHASE",
            quantity=qty,
            reference_type="PURCHASE",
            reference_id=purchase.id,
            notes=f"Pembelian #{purchase.invoice_no or purchase.id}",
            idempotency_key=_movement_key("purchase", purchase.id, p_item.id),
            created_by=get_jwt_identity()
        )

    db.session.commit()
    return api_response({"id": purchase.id, "total_amount": float(purchase.total_amount)}, "Pembelian dicatat", 201)
