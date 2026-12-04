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
get path https://data.trilliumtransit.com/gtfs/path-nj-us/path-nj-us.zip

echo
echo "== NJ TRANSIT (manual step)"
echo "NJ TRANSIT requires a free developer login, so it cannot be downloaded by this script."
echo "1. Register at https://developer.njtransit.com/registration/"
echo "2. Download the rail and bus GTFS files while signed in."
echo "3. Save them as:  data/njt-rail.gtfs.zip   and   data/njt-bus.gtfs.zip"
echo
ls -lh data
