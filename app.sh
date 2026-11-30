#!/bin/bash
# How the app starts. The S2I Python builder runs app.sh when it exists,
# and the Dockerfile uses it too.
exec gunicorn wsgi --bind 0.0.0.0:8080 --workers 2
