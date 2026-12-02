"""Add outlet ownership to operational data.

Revision ID: 41d2a7c8f590
Revises: 0d3c1b7e5f9a
Create Date: 2026-12-01
"""
from datetime import datetime

from alembic import op
import sqlalchemy as sa


revision = "41d2a7c8f590"
down_revision = "0d3c1b7e5f9a"
branch_labels = None
depends_on = None

DEFAULT_OUTLET_ID = "00000000-0000-0000-0000-000000000001"
OUTLET_TABLES = (
    "users",
    "audit_logs",
    "categories",
    "menus",
    "pricing_settings",
    "menu_variants",
    "modifier_groups",
    "modifiers",
    "sales_channels",
    "menu_channel_prices",
    "ingredients",
    "ingredient_packages",
    "stock_additions",
    "recipes",
    "recipe_items",
    "stock_movements",
    "stock_balances",
    "purchases",
    "purchase_items",
    "stock_opnames",
    "stock_opname_items",
    "tables",
    "orders",
    "order_items",
    "order_item_modifiers",
    "payments",
    "order_status_logs",
    "expense_categories",
    "expenses",
    "cash_shifts",
    "cash_movements",
    "fund_transfers",
    "fund_additions",
    "notifications",
    "sync_changes",
)


def upgrade():
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    table_names = set(inspector.get_table_names())

    if "outlets" not in table_names:
        op.create_table(
            "outlets",
            sa.Column("id", sa.String(length=36), nullable=False),
            sa.Column("name", sa.String(length=120), nullable=False),
            sa.Column("is_active", sa.Boolean(), nullable=False),
            sa.Column("is_default", sa.Boolean(), nullable=False),
            sa.Column("created_at", sa.DateTime(), nullable=False),
            sa.Column("updated_at", sa.DateTime(), nullable=False),
            sa.Column("deleted_at", sa.DateTime(), nullable=True),
            sa.Column("created_by", sa.String(length=36), nullable=True),
            sa.Column("device_id", sa.String(length=64), nullable=True),
            sa.Column("server_version", sa.BigInteger(), nullable=True),
            sa.PrimaryKeyConstraint("id"),
            sa.UniqueConstraint("name"),
        )

    now = datetime.utcnow()
    default_exists = bind.execute(
        sa.text("SELECT id FROM outlets WHERE id = :id LIMIT 1").bindparams(id=DEFAULT_OUTLET_ID)
    ).first()
    if not default_exists:
        op.bulk_insert(
            sa.table(
                "outlets",
                sa.column("id", sa.String(36)),
                sa.column("name", sa.String(120)),
                sa.column("is_active", sa.Boolean()),
                sa.column("is_default", sa.Boolean()),
                sa.column("created_at", sa.DateTime()),
                sa.column("updated_at", sa.DateTime()),
                sa.column("deleted_at", sa.DateTime()),
                sa.column("created_by", sa.String(36)),
                sa.column("device_id", sa.String(64)),
                sa.column("server_version", sa.BigInteger()),
            ),
            [{
                "id": DEFAULT_OUTLET_ID,
                "name": "Outlet Utama",
                "is_active": True,
                "is_default": True,
                "created_at": now,
                "updated_at": now,
                "deleted_at": None,
                "created_by": None,
                "device_id": None,
                "server_version": None,
            }],
        )

    for table_name in OUTLET_TABLES:
        inspector = sa.inspect(bind)
        if table_name not in inspector.get_table_names():
            continue
        columns = {column["name"] for column in inspector.get_columns(table_name)}
        if "outlet_id" not in columns:
            op.add_column(
                table_name,
                sa.Column("outlet_id", sa.String(length=36), nullable=True),
            )
        op.execute(
            sa.text(
                f"UPDATE {table_name} SET outlet_id = :outlet_id "
                "WHERE outlet_id IS NULL"
            ).bindparams(outlet_id=DEFAULT_OUTLET_ID)
        )

        inspector = sa.inspect(bind)
        indexes = {index["name"] for index in inspector.get_indexes(table_name)}
        foreign_keys = inspector.get_foreign_keys(table_name)
        with op.batch_alter_table(
            table_name,
            naming_convention={"fk": "fk_%(table_name)s_%(column_0_name)s"},
        ) as batch_op:
            batch_op.alter_column(
                "outlet_id",
                existing_type=sa.String(length=36),
                nullable=False,
            )
            if not any(
                foreign_key["constrained_columns"] == ["outlet_id"]
                and foreign_key["referred_table"] == "outlets"
                for foreign_key in foreign_keys
            ):
                batch_op.create_foreign_key(
                    f"fk_{table_name}_outlet_id",
                    "outlets",
                    ["outlet_id"],
                    ["id"],
                )
            if f"ix_{table_name}_outlet_id" not in indexes:
                batch_op.create_index(
                    f"ix_{table_name}_outlet_id",
                    ["outlet_id"],
                    unique=False,
                )


def downgrade():
    bind = op.get_bind()
    for table_name, columns in (
        ("menus", ["outlet_id", "menu_code"]),
        ("tables", ["outlet_id", "table_number"]),
        ("sales_channels", ["outlet_id", "code"]),
    ):
        duplicates = bind.execute(
            sa.text(
                f"SELECT {columns[1]} FROM {table_name} "
                "WHERE outlet_id IS NOT NULL "
                f"GROUP BY {columns[1]} HAVING COUNT(*) > 1"
            )
        ).first()
        if duplicates:
            raise RuntimeError(
                "Tidak dapat downgrade: kode menu, nomor meja, atau kode "
                "channel yang sama telah digunakan pada beberapa outlet."
            )

    with op.batch_alter_table("sales_channels") as batch_op:
        batch_op.drop_constraint("uq_sales_channel_outlet_code", type_="unique")
        batch_op.create_unique_constraint("uq_sales_channels_code", ["code"])
    with op.batch_alter_table("tables") as batch_op:
        batch_op.drop_constraint("uq_table_outlet_number", type_="unique")
        batch_op.drop_index("ix_tables_table_number")
        batch_op.create_index(
            "ix_tables_table_number",
            ["table_number"],
            unique=True,
        )
    with op.batch_alter_table("menus") as batch_op:
        batch_op.drop_constraint("uq_menu_outlet_code", type_="unique")
        batch_op.create_index("ix_menus_menu_code", ["menu_code"], unique=True)

    for table_name in reversed(OUTLET_TABLES):
        with op.batch_alter_table(table_name) as batch_op:
            batch_op.drop_index(f"ix_{table_name}_outlet_id")
            batch_op.drop_constraint(
                f"fk_{table_name}_outlet_id",
                type_="foreignkey",
            )
            batch_op.drop_column("outlet_id")
    op.drop_table("outlets")
