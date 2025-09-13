#!/usr/bin/env bash

##
## Configure standalone reverse proxy and SSL generate certs.
## Author: Isaac Gasi <isaac.gasi@gmail.com>
##

REVERSE_PROXY=nginx-proxy
REVERSE_PROXY_SSL=nginx-proxy-acme
NETWORK_SERVICE_TIER=service-tier
FLOWLB_FOLDER=.

## Helpers

### Colors
RED="\033[0;31m"
GREEN="\033[0;32m"
ORANGE="\033[0;33m"
NC="\033[0m" # No Color

### Helper functions
echo_green () {
  echo "\n\n $GREEN ====> $1 $NC \n\n"
}

echo_red () {
  echo "\n\n $RED ====> $1 $NC \n\n"
}

echo_orange () {
  echo "\n\n $ORANGE ====> $1 $NC \n\n"
}

### Load Env Vars
FILE_ENV=.env
if test -f "$FILE_ENV"; then
    echo_green "$FILE_ENV file found, loading vars."
    export $(egrep -v '^#' .env | xargs)
fi

## Setting up reverproxy
echo_orange "Cleaning up container and network before recreate."
docker container stop $REVERSE_PROXY
docker container stop $REVERSE_PROXY_SSL
docker container rm $REVERSE_PROXY
docker container rm $REVERSE_PROXY_SSL
docker network rm $NETWORK_SERVICE_TIER

echo_green "Creating $NETWORK_SERVICE_TIER network..."
docker network create $NETWORK_SERVICE_TIER

echo_green "Creating $REVERSE_PROXY..."
docker run -d -p 80:80 -p 443:443 \
    --name $REVERSE_PROXY \
    --volume "$FLOWLB_FOLDER/certs:/etc/nginx/certs" \
    --volume "$FLOWLB_FOLDER/vhost:/etc/nginx/vhost.d" \
    --volume "$FLOWLB_FOLDER/html:/usr/share/nginx/html" \
    --volume "$FLOWLB_FOLDER/custom_conf/:/etc/nginx/conf.d/" \
    --volume /var/run/docker.sock:/tmp/docker.sock:ro \
    --network $NETWORK_SERVICE_TIER \
    jwilder/nginx-proxy:alpine

echo_green "Cloning acmesh-official/acme.sh.git to be mounted..."
ACME_FOLDER="$FLOWLB_FOLDER/acme.sh"
if [ ! -d "$ACME_FOLDER" ]; then
    echo_green "$ACME_FOLDER repository is clonning"
    git clone https://github.com/acmesh-official/acme.sh.git
else 
    echo_orange "$ACME_FOLDER already exist"
fi

echo_green "Creating $REVERSE_PROXY_SSL to provide SSL/TTL certs..."
docker run -d \
    --name $REVERSE_PROXY_SSL \
    --volumes-from $REVERSE_PROXY \
    --volume /var/run/docker.sock:/var/run/docker.sock:ro \
    --volume "$FLOWLB_FOLDER/acme.sh:/etc/acme.sh" \
    --env "DEFAULT_EMAIL=isaac.gasi@gmail.com" \
    --network $NETWORK_SERVICE_TIER nginxproxy/acme-companion:latest

echo_green "Container status..."
docker ps
echo_green "Network status..."
docker network ls
