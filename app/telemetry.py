import os

from fastapi import FastAPI


def configure_telemetry(app: FastAPI) -> None:
    """Enable Azure Monitor telemetry when configured."""

    connection_string = os.getenv("APPLICATIONINSIGHTS_CONNECTION_STRING")

    if not connection_string:
        return

    from azure.monitor.opentelemetry import configure_azure_monitor
    from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor

    configure_azure_monitor(
        connection_string=connection_string,
        logger_name="exam-results",
        instrumentation_options={
            "fastapi": {"enabled": False},
        },
    )

    FastAPIInstrumentor.instrument_app(
        app,
        excluded_urls=r"/health/live,/health/ready,/static/.*",
    )
