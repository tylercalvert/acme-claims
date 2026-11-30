# Same app, built from a Dockerfile instead of the S2I builder.
# UBI images are multi-arch and run as a non-root user, so this works
# under OpenShift's default restricted security policy.
FROM registry.access.redhat.com/ubi9/python-312

COPY --chown=1001:0 requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY --chown=1001:0 . ./

USER 1001
EXPOSE 8080
CMD ["gunicorn", "wsgi", "--bind", "0.0.0.0:8080", "--access-logfile", "-"]
