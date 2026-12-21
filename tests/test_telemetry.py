from unittest.mock import patch

from fastapi import FastAPI

from app.telemetry import configure_telemetry


def test_telemetry_disabled_without_connection_string(monkeypatch):
    monkeypatch.delenv(
        "APPLICATIONINSIGHTS_CONNECTION_STRING",
        raising=False,
    )

    application = FastAPI()

    with patch("azure.monitor.opentelemetry.configure_azure_monitor") as monitor:
        configure_telemetry(application)

        monitor.assert_not_called()


def test_telemetry_enabled_with_connection_string(monkeypatch):
    monkeypatch.setenv(
        "APPLICATIONINSIGHTS_CONNECTION_STRING",
        "InstrumentationKey=test-key",
    )

    application = FastAPI()

    with (
        patch("azure.monitor.opentelemetry.configure_azure_monitor") as monitor,
        patch(
            "opentelemetry.instrumentation.fastapi.FastAPIInstrumentor.instrument_app"
        ) as instrument,
    ):
        configure_telemetry(application)

        monitor.assert_called_once()
        instrument.assert_called_once()

        assert monitor.call_args.kwargs["logger_name"] == "exam-results"
        assert (
            monitor.call_args.kwargs["connection_string"]
            == "InstrumentationKey=test-key"
        )
        assert instrument.call_args.args[0] is application
