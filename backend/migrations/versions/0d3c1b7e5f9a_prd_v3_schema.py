"""Add PRD v3 catalog, inventory, role, finance, and order fields.

Revision ID: 0d3c1b7e5f9a
Revises: 2d5a78c1f3b4
Create Date: 2026-11-30
"""
from alembic import op
import sqlalchemy as sa


revision = "0d3c1b7e5f9a"
down_revision = "2d5a78c1f3b4"
branch_labels = None
depends_on = None


def upgrade():
    with op.batch_alter_table("menus") as batch_op:
        batch_op.add_column(sa.Column("menu_code", sa.String(length=50), nullable=True))
        batch_op.add_column(sa.Column("temperature_type", sa.String(length=20), nullable=False, server_default="PILIHAN"))
        batch_op.add_column(sa.Column("hpp_hot", sa.Numeric(15, 2), nullable=True))
        batch_op.add_column(sa.Column("hpp_iced", sa.Numeric(15, 2), nullable=True))
        batch_op.create_index("ix_menus_menu_code", ["menu_code"], unique=True)

    with op.batch_alter_table("recipes") as batch_op:
        batch_op.add_column(sa.Column("temperature_type", sa.String(length=20), nullable=False, server_default="UMUM"))

    with op.batch_alter_table("order_items") as batch_op:
        batch_op.add_column(sa.Column("temperature_type", sa.String(length=10), nullable=False, server_default="HOT"))
        batch_op.add_column(sa.Column("hpp_at_transaction", sa.Numeric(15, 2), nullable=False, server_default="0"))

    with op.batch_alter_table("expenses") as batch_op:
        batch_op.add_column(sa.Column("name", sa.String(length=150), nullable=True))
        batch_op.add_column(sa.Column("expense_type", sa.String(length=20), nullable=False, server_default="UMUM"))
        batch_op.add_column(sa.Column("fund", sa.String(length=10), nullable=False, server_default="CASH"))
        batch_op.alter_column("category_id", existing_type=sa.String(length=36), nullable=True)

    op.create_table(
        "roles",
        sa.Column("name", sa.String(length=50), nullable=False),
        sa.Column("is_builtin", sa.Boolean(), nullable=False),
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("name"),
    )
    op.create_table(
        "permissions",
        sa.Column("page", sa.String(length=50), nullable=False),
        sa.Column("action", sa.String(length=20), nullable=False),
        sa.Column("code", sa.String(length=100), nullable=False),
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("code"),
    )
    op.create_table(
        "user_permissions",
        sa.Column("user_id", sa.String(length=36), nullable=False),
        sa.Column("permission_id", sa.String(length=36), nullable=False),
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
        sa.ForeignKeyConstraint(["permission_id"], ["permissions.id"]),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
    )
    op.create_table(
        "pricing_settings",
        sa.Column("auto_price_enabled", sa.Boolean(), nullable=False),
        sa.Column("markup_percent", sa.Numeric(7, 2), nullable=False),
        sa.Column("rounding", sa.String(length=20), nullable=False),
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_table(
        "ingredient_packages",
        sa.Column("ingredient_id", sa.String(length=36), nullable=False),
        sa.Column("package_name", sa.String(length=150), nullable=False),
        sa.Column("package_size", sa.Numeric(15, 4), nullable=False),
        sa.Column("unit_symbol", sa.String(length=20), nullable=False),
        sa.Column("package_price", sa.Numeric(15, 2), nullable=False),
        sa.Column("unit_price", sa.Numeric(15, 4), nullable=False),
        sa.Column("pushed_to_stock", sa.Boolean(), nullable=False),
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
        sa.ForeignKeyConstraint(["ingredient_id"], ["ingredients.id"]),
    )
    op.create_table(
        "stock_additions",
        sa.Column("ingredient_id", sa.String(length=36), nullable=False),
        sa.Column("package_id", sa.String(length=36), nullable=True),
        sa.Column("package_name", sa.String(length=150), nullable=False),
        sa.Column("package_size", sa.Numeric(15, 4), nullable=False),
        sa.Column("unit_symbol", sa.String(length=20), nullable=False),
        sa.Column("package_price", sa.Numeric(15, 2), nullable=False),
        sa.Column("unit_price", sa.Numeric(15, 4), nullable=False),
        sa.Column("idempotency_key", sa.String(length=64), nullable=True),
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
        sa.ForeignKeyConstraint(["ingredient_id"], ["ingredients.id"]),
        sa.ForeignKeyConstraint(["package_id"], ["ingredient_packages.id"]),
        sa.UniqueConstraint("idempotency_key"),
    )
    op.create_table(
        "fund_transfers",
        sa.Column("transfer_date", sa.DateTime(), nullable=False),
        sa.Column("from_fund", sa.String(length=10), nullable=False),
        sa.Column("to_fund", sa.String(length=10), nullable=False),
        sa.Column("amount", sa.Numeric(15, 2), nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column("idempotency_key", sa.String(length=64), nullable=True),
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("idempotency_key"),
    )
    op.create_table(
        "fund_additions",
        sa.Column("addition_date", sa.DateTime(), nullable=False),
        sa.Column("fund", sa.String(length=10), nullable=False),
        sa.Column("amount", sa.Numeric(15, 2), nullable=False),
        sa.Column("notes", sa.Text(), nullable=True),
        sa.Column("idempotency_key", sa.String(length=64), nullable=True),
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("idempotency_key"),
    )


def downgrade():
    for table in ("fund_additions", "fund_transfers", "stock_additions", "ingredient_packages", "pricing_settings", "user_permissions", "permissions", "roles"):
        op.drop_table(table)
