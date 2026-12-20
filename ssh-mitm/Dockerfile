FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e AS build

ARG BUILD_VERSION

# uv installs into a venv, so PEP 668 does not apply and
# --break-system-packages is no longer needed. uv comes from the alpine
# community repo because ghcr.io/astral-sh/uv is amd64/arm64 only.
ENV UV_PROJECT_ENVIRONMENT=/opt/venv \
	UV_NO_CACHE=1 \
	UV_LINK_MODE=copy \
	UV_PYTHON_DOWNLOADS=never

COPY pyproject.toml uv.lock ./

RUN \
	apk update && \
	apk upgrade -a && \
	apk --no-cache add build-base cargo libffi-dev openssl-dev python3 python3-dev uv && \
	uv sync --frozen --no-install-project --no-dev --python /usr/bin/python3 && \
	find /opt/venv -name '__pycache__' -print0 | xargs -0 -n1 rm -rf && \
	apk add --no-cache binutils && \
	find /opt/venv -type f \( -name '*.so' -o -name '*.so.[0-9]*' \) -exec strip --strip-unneeded {} +


# --------------------------------------------------------------------------


FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e

# the venv symlinks its interpreter, so python3 must be at the same path
RUN \
	apk update && \
	apk upgrade -a && \
	apk --no-cache add ca-certificates openssh-keygen openssl python3 && \
	rm -rf /var/cache/apk/* && \
	find /usr/lib/ -name '__pycache__' -print0 | xargs -0 -n1 rm -rf && \
	find /usr/lib/ -name '*.pyc' -print0 | xargs -0 -n1 rm -rf

COPY --from=build /opt/venv /opt/venv

ENV PATH="/opt/venv/bin:${PATH}"

# smoke test, then drop the bytecode the test run just generated
RUN ssh-mitm --version && \
	find /opt/venv -name '__pycache__' -print0 | xargs -0 -n1 rm -rf && \
	sed -n "s/^P://p" /lib/apk/db/installed | grep -vxE "apk-tools|libapk" > /etc/apk/world && apk --no-network --purge del -q apk-tools && rm -rf /var/cache/apk

LABEL org.opencontainers.image.authors="Jauder Ho <jauderho@users.noreply.github.com>"
LABEL org.opencontainers.image.url="https://github.com/jauderho/dockerfiles"
LABEL org.opencontainers.image.documentation="https://github.com/jauderho/dockerfiles"
LABEL org.opencontainers.image.source="https://github.com/jauderho/dockerfiles"
LABEL org.opencontainers.image.title="jauderho/ssh-mitm"
LABEL org.opencontainers.image.description="SSH-MITM is a man in the middle SSH server for security audits and malware analysis"

WORKDIR /work

EXPOSE 10022
# ENV
# STOPSIGNAL
HEALTHCHECK NONE
# USER

ENTRYPOINT ["ssh-mitm"]
CMD ["-h"]
