"""Add outlet-specific receipt templates.

Revision ID: 8d4a2c91f6b3
Revises: 5c8e21a6d4f0
"""
from alembic import op
import sqlalchemy as sa


revision = "8d4a2c91f6b3"
down_revision = "5c8e21a6d4f0"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "receipt_templates",
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
        sa.Column("deleted_at", sa.DateTime(), nullable=True),
        sa.Column("created_by", sa.String(length=36), nullable=True),
        sa.Column("device_id", sa.String(length=64), nullable=True),
        sa.Column("server_version", sa.BigInteger(), nullable=True),
        sa.Column("outlet_id", sa.String(length=36), nullable=False),
        sa.Column("store_name", sa.String(length=100), nullable=False),
        sa.Column("address", sa.String(length=255), nullable=False),
        sa.Column("phone", sa.String(length=32), nullable=False),
        sa.Column("header_text", sa.Text(), nullable=False),
        sa.Column("footer_text", sa.Text(), nullable=False),
        sa.Column("additional_note", sa.Text(), nullable=False),
        sa.ForeignKeyConstraint(["outlet_id"], ["outlets.id"]),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint("outlet_id", name="uq_receipt_templates_outlet"),
    )
    op.create_index(
        "ix_receipt_templates_created_at",
        "receipt_templates",
        ["created_at"],
        unique=False,
    )
    op.create_index(
        "ix_receipt_templates_outlet_id",
        "receipt_templates",
        ["outlet_id"],
        unique=False,
    )
    op.create_index(
        "ix_receipt_templates_server_version",
        "receipt_templates",
        ["server_version"],
        unique=False,
    )


def downgrade():
    op.drop_index("ix_receipt_templates_server_version", table_name="receipt_templates")
    op.drop_index("ix_receipt_templates_outlet_id", table_name="receipt_templates")
    op.drop_index("ix_receipt_templates_created_at", table_name="receipt_templates")
    op.drop_table("receipt_templates")
