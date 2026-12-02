from datetime import datetime, timedelta, timezone


def parse_report_period(
    start_date,
    end_date,
    start_datetime=None,
    end_datetime=None,
):
    if start_datetime is not None or end_datetime is not None:
        if not start_datetime or not end_datetime:
            raise ValueError(
                "start_datetime dan end_datetime harus diisi bersama"
            )
        start = _parse_datetime(start_datetime)
        end = _parse_datetime(end_datetime)
    else:
        try:
            start = (
                datetime.strptime(start_date, "%Y-%m-%d").replace(
                    tzinfo=timezone.utc
                )
                if start_date else None
            )
            end = (
                datetime.strptime(end_date, "%Y-%m-%d").replace(
                    tzinfo=timezone.utc
                ) + timedelta(days=1)
                if end_date else None
            )
        except (TypeError, ValueError) as error:
            raise ValueError(
                "Tanggal harus menggunakan format YYYY-MM-DD"
            ) from error

    if start and end and start >= end:
        raise ValueError("start_date tidak boleh setelah end_date")
    return start, end


def _parse_datetime(value):
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except (AttributeError, TypeError, ValueError) as error:
        raise ValueError(
            "Batas waktu harus menggunakan format ISO-8601"
        ) from error
    if parsed.tzinfo is None or parsed.utcoffset() is None:
        raise ValueError("Batas waktu harus menyertakan zona waktu")
    return parsed.astimezone(timezone.utc)


def serialize_utc_datetime(value):
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    else:
        value = value.astimezone(timezone.utc)
    return value.isoformat()
