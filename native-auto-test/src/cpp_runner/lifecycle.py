"""Cancellation boundaries for resources owned by the Linux controller."""
import asyncio


async def finish(operation):
    """Propagate cancellation after the in-flight mutation or cleanup completes."""
    task = asyncio.create_task(operation)
    try:
        return await asyncio.shield(task)
    except asyncio.CancelledError:
        await task
        raise
