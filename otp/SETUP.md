# OpenTripPlanner on ASHubuntu

This gives the planner page its own routing engine, with no daily limits. Plan on about an hour, plus waiting for downloads and the graph build.

## Who runs this

Run every command below with `sudo` if you are not logged in as root. Keep in mind that `/root` can only be read by root, so another user cannot `cd` into `/root/mnt/otp` without it. The simplest way is to open a root shell once with `sudo -i`, and the commands then work as written.

## 0. Check the server first

```
free -h
df -h /root/mnt
```

The graph build needs several GB of free memory. If the server has under 8 GB total, lower `OTP_BUILD_HEAP` in step 4 and stop some other containers during the build. You need roughly 5 GB of disk.

## 1. Copy this folder to the server

```
sudo mkdir -p /root/mnt/otp
git clone https://github.com/ash-development/transit-planner.git /tmp/tp
sudo cp -r /tmp/tp/otp/. /root/mnt/otp/
cd /root/mnt/otp
```

## 2. Download street map and schedules

```
sudo apt install -y curl unzip osmium-tool
sudo chmod +x fetch-data.sh
sudo ./fetch-data.sh
```

This fetches OpenStreetMap for NJ and NY, trims it to North Jersey and NYC, and downloads MTA subway, MTA Manhattan bus and PATH schedules. If one line says it could not download a valid zip, the address moved. Find the current one on transit.land and edit the script.

## 3. NJ TRANSIT schedules

The download script already pulls public copies of the NJ TRANSIT rail and bus schedules, so you can build right away. When your developer account is approved at developer.njtransit.com, download the official rail and bus files and save them in `/root/mnt/otp/data/` as `njt-rail.gtfs.zip` and `njt-bus.gtfs.zip`, replacing the public copies. Their terms allow downloading and hosting the data on your own server, which is what this does. Do not point the page at NJ TRANSIT's own servers.

## PATH schedule

The PATH file the script downloads ended service on 2026-06-01, so PATH trips will be missing. For a current one, make a free account at transit.land to get an API key, then run:

```
sudo TRANSITLAND_API_KEY=yourkey ./fetch-data.sh
```

## 4. Build the graph, then start the server

Optional, to change memory: create `/root/mnt/otp/.env` with `OTP_BUILD_HEAP=6G` and `OTP_HEAP=4G`.

```
sudo docker compose --profile build run --rm otp-build
sudo docker compose up -d otp
sudo docker compose logs -f otp
```

The build takes a while and ends by writing `data/graph.obj`. When the log says the server is running, test it on the server:

```
curl -s localhost:8082/otp/gtfs/v1 -H 'Content-Type: application/json' \
  -d '{"query":"{ stops { name } }"}' | head -c 300
```

If the image tag is not found, check the current versions on Docker Hub (opentripplanner/opentripplanner) and set `OTP_VERSION` in `.env`.

## 5. Put it on the web

1. Add a DNS A record for `otp.ashie.lol` pointing at the server.
2. Copy `apache-otp.conf` to `/etc/apache2/sites-available/otp.ashie.lol.conf`.
3. Run:

```
sudo a2enmod proxy proxy_http headers rewrite ssl
sudo a2ensite otp.ashie.lol
sudo systemctl reload apache2
sudo certbot --apache -d otp.ashie.lol
```

The config only allows calls from `https://ash-development.github.io`. Anyone who finds the address can still call it directly, so do not put anything private on it.

## 6. Use it in the planner

Open the planner, go to Settings, set Routing engine to "My OpenTripPlanner server", and enter `https://otp.ashie.lol`. Run a search.

## Keeping it fresh

Schedules change. About once a month, rerun `sudo ./fetch-data.sh`, replace the NJ TRANSIT files, then run the build command and `sudo docker compose restart otp`.

## If something fails

- **Build runs out of memory:** raise `OTP_BUILD_HEAP` or free memory, then rebuild.
- **Page says the request was blocked:** the CORS lines in the Apache config do not match the page address, or the site is not on https.
- **No transit results:** check that the NJ TRANSIT zips are in `data/` and that `sudo docker compose logs otp` shows the graph loaded.
