# Carries the finished ISO, so it can be downloaded from Docker Hub.
# This is a parcel, not a runnable container: WistOS is a full desktop OS.
FROM scratch
COPY wistos-amd64.iso SHA256SUMS /
# Never runs. "docker create" just needs a command to be named.
CMD ["/wistos-amd64.iso"]
