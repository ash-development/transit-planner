#!/usr/bin/env bash
# Downloads the street map and the public transit schedules into ./data
# Needs: curl, unzip, osmium-tool  (sudo apt install -y curl unzip osmium-tool)
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p data tmp

# Bounding box that covers North Jersey, the Philly side of NJ is not included.
# west,south,east,north
BBOX="-75.0,40.3,-73.6,41.2"

echo "== Street map (OpenStreetMap, from Geofabrik)"
curl -fL -o tmp/new-jersey.osm.pbf https://download.geofabrik.de/north-america/us/new-jersey-latest.osm.pbf
curl -fL -o tmp/new-york.osm.pbf  https://download.geofabrik.de/north-america/us/new-york-latest.osm.pbf
osmium merge tmp/new-jersey.osm.pbf tmp/new-york.osm.pbf -o tmp/merged.osm.pbf --overwrite
osmium extract -b "$BBOX" tmp/merged.osm.pbf -o data/corridor.osm.pbf --overwrite
rm -f tmp/*.osm.pbf

echo "== Public schedules"
get() {  # name url
  echo "-- $1"
  if curl -fL --retry 2 -o "data/$1.gtfs.zip.part" "$2" && unzip -tq "data/$1.gtfs.zip.part" >/dev/null 2>&1; then
    mv "data/$1.gtfs.zip.part" "data/$1.gtfs.zip"
  else
    rm -f "data/$1.gtfs.zip.part"
    echo "   could not download a valid zip for $1. Check the address in this script."
  fi
}
get mta-subway https://rrgtfsfeeds.s3.amazonaws.com/gtfs_subway.zip
get mta-bus-manhattan https://rrgtfsfeeds.s3.amazonaws.com/gtfs_m.zip
# PATH: if this address has moved, find the current one on https://www.transit.land (search "PATH") and edit it here.
# This copy of the PATH schedule ended on 2026-06-01. If you have a free Transitland key, run:
#   TRANSITLAND_API_KEY=yourkey ./fetch-data.sh
if [ -n "${TRANSITLAND_API_KEY:-}" ]; then
  get path "https://transit.land/api/v2/rest/feeds/f-dr5r-path~nj~us/download_latest_feed_version?apikey=${TRANSITLAND_API_KEY}"
else
  get path https://data.trilliumtransit.com/gtfs/path-nj-us/path-nj-us.zip
  echo "   warning: this PATH schedule is expired, so PATH trips will be missing. See SETUP.md."
fi

echo
echo "== NJ TRANSIT (public copies from the Mobility Database, until your developer login is approved)"
echo "Once approved, replace these two files with the official downloads from developer.njtransit.com."
get njt-rail https://files.mobilitydatabase.org/mdb-509/latest.zip
get njt-bus  https://files.mobilitydatabase.org/mdb-508/latest.zip
echo
ls -lh data
