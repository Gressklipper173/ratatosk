# Base images are pinned by digest so two builds of one commit match. To update: look up the
# new digests, rebuild, and check the Update button still works (the compose flags it relies on
# can change between docker CLI releases).
# docker CLI + compose plugin, used only by the Update button
FROM docker:29.10.1-cli@sha256:4e60c31615e83523afbb59773b25d055c0da9edcd5f80a4c6a6eebad49de1a25 AS dockercli

FROM python:3.12.15-slim@sha256:05cda9777409a9c3ffddd94a4c476b79f0769a0b4857f0c7ed9226b6800b0d6f

WORKDIR /app

# requirements.txt is generated with hashes from requirements.in (see the note in that file)
COPY requirements.txt .
RUN pip install --no-cache-dir --require-hashes -r requirements.txt

COPY --from=dockercli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=dockercli /usr/local/libexec/docker/cli-plugins/docker-compose /usr/local/libexec/docker/cli-plugins/docker-compose

COPY VERSION ./
COPY app.py activity.py editor.py integrations.py handlers.py schedules.py pinned.py ./
COPY adapters/ adapters/
COPY templates/ templates/
COPY static/ static/

LABEL org.opencontainers.image.title="Ratatosk" \
      org.opencontainers.image.description="A self-hosted dashboard for the containers on one Docker host" \
      org.opencontainers.image.source="https://github.com/Gressklipper173/ratatosk" \
      org.opencontainers.image.licenses="MIT"

# /data is a declared volume: a bare `docker run` without -v gets an anonymous one, so name it
# (the compose file does) if you want to find your data again
VOLUME /data
EXPOSE 8090

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD python -c "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8090/healthz', timeout=4).status == 200 else 1)"

# single worker: the setup token and login throttle live in process memory
CMD ["gunicorn", "-b", "0.0.0.0:8090", "-w", "1", "--threads", "8", "app:app"]
