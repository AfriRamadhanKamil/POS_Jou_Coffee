"""Add QR order contact details and delivery channel URLs.

Revision ID: 5c8e21a6d4f0
Revises: 41d2a7c8f590
"""
from alembic import op
import sqlalchemy as sa


revision = "5c8e21a6d4f0"
down_revision = "41d2a7c8f590"
branch_labels = None
depends_on = None


def upgrade():
    op.add_column(
        "orders",
        sa.Column("table_number", sa.String(length=50), nullable=True),
    )
    op.add_column(
        "orders",
        sa.Column("customer_phone", sa.String(length=32), nullable=True),
    )
    op.add_column(
        "sales_channels",
        sa.Column("delivery_url", sa.String(length=2048), nullable=True),
    )


def downgrade():
    op.drop_column("sales_channels", "delivery_url")
    op.drop_column("orders", "customer_phone")
    op.drop_column("orders", "table_number")
