# Build the image from a fork using its repo URL (e.g. the local repo's "origin" remote):
#   docker build --build-arg REPO_URL="$(git remote get-url origin)" -t amiga-gcc .

# Specify custom targets (default: all all-sdk):
#   docker build --build-arg TARGETS=min -t amiga-gcc .

FROM debian:10.4-slim AS builder

RUN echo deb http://archive.debian.org/debian/ buster main >/etc/apt/sources.list &&\
 echo deb-src http://archive.debian.org/debian/ buster main >>/etc/apt/sources.list &&\
 echo deb http://archive.debian.org/debian-security buster/updates main >>/etc/apt/sources.list &&\
 echo deb-src http://archive.debian.org/debian-security buster/updates main >>/etc/apt/sources.list &&\
 echo deb http://archive.debian.org/debian/ buster-updates main >>/etc/apt/sources.list &&\
 echo deb-src http://archive.debian.org/debian/ buster-updates main >>/etc/apt/sources.list

RUN apt-get -y update &&\
    apt-get -y install make wget git gcc g++ libgmp-dev libmpfr-dev libmpc-dev flex bison gettext texinfo ncurses-dev autoconf rsync

ARG REPO_URL=https://franke.ms/git/bebbo/amiga-gcc
ARG TARGETS=all all-sdk

RUN git clone "$REPO_URL" amiga-gcc &&\
    cd amiga-gcc &&\
    make update -j &&\
    make $TARGETS -j8



FROM debian:10.4-slim

COPY --from=builder /opt/amiga /opt/amiga

RUN echo deb http://archive.debian.org/debian/ buster main >/etc/apt/sources.list &&\
    apt-get -y update &&\
    apt-get -y install make git libmpc3 libmpfr6 libgmp10

RUN chmod o+r -R /opt/amiga &&\
    useradd -m -s /bin/bash test &&\
    echo 'export PATH=$PATH:/opt/amiga/bin' >> /home/test/.bashrc

