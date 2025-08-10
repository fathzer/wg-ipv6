# wg-ipv6
A try to create a wireguard vpn that requires ip v6 only address to serve ip v4 &amp; v6 traffic

Warning this is a proof of concept and should not be used in production, this repository can move or being deleted at anytime.

Nevertheless, comments are welcome.

## Usage

First create a docker network with the following command (simply run once):
```bash
docker network create --driver bridge --ipv6 --subnet fd86:ea04:1115::/64 --gateway fd86:ea04:1115::1 wg-ipv6-net
```

Then run the following command:
```bash
docker run -d \
  --net wg-ipv6-net \
  --ip6 fd86:ea04:1115::1 \
  --cap-add=NET_ADMIN \
  --cap-add=SYS_MODULE \
  --privileged \
  -p 51820:51820/udp \
  --name wg-ipv6 \
  --restart unless-stopped \
  fathzer/wg-ipv6
```

## How to build the image
```bash
docker build -t fathzer/wg-ipv6 .
```
