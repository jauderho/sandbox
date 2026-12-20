# This is a dummy Dockerfile only used for tracking container digest to version mappings
USER nobody
HEALTHCHECK echo

# Ubuntu 26.04
FROM ubuntu:27.04@sha256:b64697216c22662a1a233b17efe743e2776cc7f2f01dfa708741ecff17e263a1 AS ubuntu-base

# Alma Linux 10.2
FROM almalinux:10.3-minimal@sha256:61a5d87b6ef31f1db8ac1a6f24fe99bc90e93ecc1234c56a61fc5caf980d8a3b AS almalinux-base

# Alpine 3.24
FROM alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e AS alpine-base

# Go 1.26 on Alpine 3.24
FROM golang:1.27.5-alpine3.25@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS golang-base

# Node 26 on Alpine 3.24
FROM node:26.15.1-alpine3.25@sha256:5f34ae846dc28d3666d2929d94301a3cf79ca946c36f467525ee869dfb171e33 AS node-base
