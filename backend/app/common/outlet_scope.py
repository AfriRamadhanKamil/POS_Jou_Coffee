from flask import g, has_request_context
from sqlalchemy import event
from sqlalchemy.orm import Session, with_loader_criteria

from app.common.models import Outlet, OutletScopedModel
from app.extensions import db


def register_outlet_scope_events():
    if not event.contains(Session, "do_orm_execute", _apply_outlet_scope):
        event.listen(Session, "do_orm_execute", _apply_outlet_scope)
    if not event.contains(Session, "before_flush", _assign_outlet_on_insert):
        event.listen(Session, "before_flush", _assign_outlet_on_insert)


def set_public_outlet_scope(outlet_id):
    g.outlet_id = outlet_id


def _apply_outlet_scope(execute_state):
    if not (
        execute_state.is_select
        or execute_state.is_update
        or execute_state.is_delete
    ):
        return
    if execute_state.execution_options.get("include_all_outlets"):
        return
    outlet_id = getattr(g, "outlet_id", None) if has_request_context() else None
    if outlet_id is None:
        return
    execute_state.statement = execute_state.statement.options(
        with_loader_criteria(
            OutletScopedModel,
            lambda model: model.outlet_id == outlet_id,
            include_aliases=True,
        )
    )


def _assign_outlet_on_insert(session, flush_context, instances):
    scoped_objects = [
        item for item in session.new if isinstance(item, OutletScopedModel)
    ]
    if not scoped_objects:
        return

    outlet_id = getattr(g, "outlet_id", None) if has_request_context() else None
    if outlet_id is None:
        outlet_id = session.query(Outlet.id).filter_by(is_default=True).scalar()
    if outlet_id is None:
        raise RuntimeError("Outlet default belum tersedia.")

    for item in scoped_objects:
        if getattr(item, "outlet_id", None) is None:
            item.outlet_id = outlet_id
