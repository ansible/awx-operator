FROM golang:1.26.10 AS sdk-builder

ENV GOTOOLCHAIN=local
WORKDIR /src/sdk

RUN git init \
 && git remote add origin https://github.com/operator-framework/operator-sdk.git \
 && git fetch --depth=1 origin 2fd7019f856cdb6f6618e2c3c80d15c3c79d1b6c \
 && git checkout --detach FETCH_HEAD

RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build \
      -ldflags "-X github.com/operator-framework/operator-sdk/version.GitVersion=v0.17.0-go1.26.10-patch1 -X github.com/operator-framework/operator-sdk/version.GitCommit=2fd7019f856cdb6f6618e2c3c80d15c3c79d1b6c" \
      -o /out/ansible-operator \
      ./cmd/operator-sdk

RUN go build -o /tmp/scaffold-ansible-image \
      ./hack/image/ansible/scaffold-ansible-image.go \
 && mkdir -p /out/runtime \
 && cd /out/runtime \
 && /tmp/scaffold-ansible-image

RUN go version -m /out/ansible-operator

FROM golang:1.26.10 AS kubectl-builder

ENV GOTOOLCHAIN=local
WORKDIR /src/kubernetes

RUN git init \
 && git remote add origin https://github.com/kubernetes/kubernetes.git \
 && git fetch --depth=1 origin 2e7996e3e2712684bc73f0dec0200d64eec7fe40 \
 && git checkout --detach FETCH_HEAD

RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build -mod=vendor \
      -ldflags "-X k8s.io/component-base/version.gitVersion=v1.18.3-go1.26.10-patch1 -X k8s.io/component-base/version.gitCommit=2e7996e3e2712684bc73f0dec0200d64eec7fe40 -X k8s.io/component-base/version.gitTreeState=clean" \
      -o /out/kubectl \
      ./cmd/kubectl

RUN go version -m /out/kubectl

FROM registry.access.redhat.com/ubi8/ubi

ENV OPERATOR=/usr/local/bin/ansible-operator \
    USER_UID=1001 \
    USER_NAME=ansible-operator \
    HOME=/opt/ansible

RUN mkdir -p /etc/ansible \
 && echo "localhost ansible_connection=local" > /etc/ansible/hosts \
 && printf '[defaults]\nroles_path = /opt/ansible/roles\nlibrary = /usr/share/ansible/openshift\n' \
      > /etc/ansible/ansible.cfg

RUN dnf -y --disableplugin=subscription-manager update \
 && dnf -y --disableplugin=subscription-manager install \
      ca-certificates brotli \
      libffi-devel openssl-devel python36-devel gcc \
      python3-pip python3-setuptools \
 && FEDORA=$(case $(arch) in ppc64le|s390x) echo fedora-secondary ;; *) echo fedora/linux ;; esac) \
 && dnf -y --disableplugin=subscription-manager install \
      https://archives.fedoraproject.org/pub/archive/$FEDORA/releases/30/Everything/$(arch)/os/Packages/i/inotify-tools-3.14-16.fc30.$(arch).rpm \
 && python3 -m pip install --no-cache-dir --upgrade pip==21.3.1 \
 && python3 -m pip install --no-cache-dir --ignore-installed \
      ipaddress \
      ansible-runner==1.3.4 \
      ansible-runner-http==1.0.0 \
      'openshift~=0.10.0' \
      'ansible~=2.9' \
      jmespath \
 && dnf -y --disableplugin=subscription-manager remove \
      gcc libffi-devel openssl-devel python36-devel \
 && update-ca-trust extract \
 && rpm -q brotli ca-certificates \
 && dnf clean all

COPY --from=sdk-builder /out/ansible-operator /usr/local/bin/ansible-operator
COPY --from=sdk-builder /out/runtime/bin/ /usr/local/bin/
COPY --from=kubectl-builder /out/kubectl /usr/local/bin/kubectl

RUN /usr/local/bin/user_setup \
 && mkdir -p ${HOME}/.ansible/tmp \
 && chown -R ${USER_UID}:0 ${HOME} \
 && chmod -R ug+rwx ${HOME}

RUN curl --fail --location \
      -o /tini \
      https://github.com/krallin/tini/releases/download/v0.19.0/tini-amd64 \
 && chmod +x /tini

USER 1001

COPY requirements.yml ${HOME}/requirements.yml
RUN ansible-galaxy collection install -r ${HOME}/requirements.yml \
 && chmod -R ug+rwx ${HOME}/.ansible

COPY watches.yaml ${HOME}/watches.yaml
COPY main.yml ${HOME}/main.yml
COPY roles/ ${HOME}/roles/

ENTRYPOINT ["/tini", "--", "/usr/local/bin/entrypoint"]
