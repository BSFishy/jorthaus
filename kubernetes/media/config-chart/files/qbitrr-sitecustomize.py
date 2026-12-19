"""Preserve only the ingress scheme header for qBitrr's Waitress web server."""

from functools import wraps

import waitress


_original_create_server = waitress.create_server


@wraps(_original_create_server)
def _create_server_with_forwarded_proto(*args, **kwargs):
    kwargs.setdefault("trusted_proxy", "*")
    kwargs.setdefault("trusted_proxy_headers", "x-forwarded-proto")
    return _original_create_server(*args, **kwargs)


_create_server_with_forwarded_proto.qbitrr_trusted_forwarded_proto = True
waitress.create_server = _create_server_with_forwarded_proto
