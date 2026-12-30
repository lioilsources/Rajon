# The binary is built on the Mac (deploy.sh): the NAS disk is slow for image builds.
FROM scratch
COPY relay /relay
USER 65534:65534
ENTRYPOINT ["/relay"]
