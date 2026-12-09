# SPIKE (AAP-105446): temporarily pointed at a locally-built base image with
# ansible-core 2.20.12 (upstream operator-framework/ansible-operator-plugins#254,
# not yet merged/released) to scope compatibility changes needed for the
# ansible-core 2.18->2.20 jump (fixes CVE-2026-105929). Do not merge.
FROM quay.io/chadams/ansible-operator:core2.20.12-spike

USER root
RUN microdnf update -y && \
    microdnf install -y openssl

USER 1001

ARG DEFAULT_AWX_VERSION
ARG OPERATOR_VERSION
ENV DEFAULT_AWX_VERSION=${DEFAULT_AWX_VERSION}
ENV OPERATOR_VERSION=${OPERATOR_VERSION}

COPY requirements.yml ${HOME}/requirements.yml
RUN ansible-galaxy collection install -r ${HOME}/requirements.yml \
 && chmod -R ug+rwx ${HOME}/.ansible

COPY watches.yaml ${HOME}/watches.yaml
COPY roles/ ${HOME}/roles/
COPY playbooks/ ${HOME}/playbooks/

ENTRYPOINT ["/tini", "--", "/usr/local/bin/ansible-operator", "run", \
    "--watches-file=./watches.yaml", \
    "--reconcile-period=0s" \
    ]
