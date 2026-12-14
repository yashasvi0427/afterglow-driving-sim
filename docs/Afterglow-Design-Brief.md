# Afterglow | The first two drives

Design proposal for the Codex development project · 14 December 2026

**A player should recognise the corner before the map names it, feel a bad landing through the steering and remember why the garage bill is there.** Start with the same everyday hatchback in two places. The player can take a fare, deliver something, prepare for a tournament or simply drive.

The [browser prototype](https://afterglow-bay-run.yashasvi-0427.chatgpt.site) is a private visual reference. Preserve its clean view of the road, warm light, legible instruments and instant free ride. The new game should have physical street geometry, independent wheels and steering under player control. Keep the two locations as separate playable areas with one garage and wallet. Travel between them can happen through the garage menu.

## 01 | Marine Drive, Mumbai

**First drive** · Start near Nariman Point. A theatre audience is leaving. Pick up a passenger near the venue and take them to the Soona Mahal corner. A divided road should make arriving on the right side matter. Build the return path before adding a timer. Use left-hand traffic and give the player a view along the waterfront.

| Real reference | Evidence and purpose |
| --- | --- |
| M01 · Tata Theatre, NCPA | [Venue](https://ncpamumbai.com/venue/tata-theatre) and [mapped building](https://mapcarta.com/W207413334). Model the crowd as a fictional event. Check the entrance separately. |
| M02 · Trident, Nariman Point | [Hotel gallery](https://www.tridenthotels.com/hotels-in-mumbai-nariman-point/photo-gallery/). A recognisable start near the seafront. |
| M03 · Soona Mahal | [Art Deco Mumbai inventory](https://www.artdecomumbai.com/inventory/soona-mahal/) and [street photograph](https://artdecomumbai.com/wp-content/uploads/2017/06/INN_Marine-Drive_Soona-Mahal_9a.jpg). Build the rounded corner, projecting balcony bands, rooftop turret and recessed street-level shops. [Pizza By The Bay](https://www.district.in/dining/mumbai/pizza-by-the-bay-churchgate) is listed at 143, Soona Mahal, Marine Drive, Churchgate. Confirm the contemporary frontage separately. |
| M04 · Wankhede Stadium | [Mapped building](https://mapcarta.com/25585090). A potential later event destination. Do not assume vehicle access through a stadium gate. |
| Petrol station | [IndianOil Marine Lines](https://locator.iocl.com/indianoil-petrol-pump-marine-lines-coco-iii-marine-lines-petrol-pump-netaji-subhash-chandra-road-mumbai-200049/Home), Plot 100 A & B, Netaji Subhash Chandra Road. Confirm the forecourt entrance and exit before adding a fuel stop. |
| Seafront | [Promenade reference by Jishnu12684](https://commons.wikimedia.org/wiki/File:Marine_drive_in_Mumbai.jpg). Capture the bay curve, low sea wall and streetlight spacing from driver height. |

**First playable section** · Establish the hotel and Soona Mahal approach, then expand to the theatre and fuel stop. The M02 and M03 reference points are roughly 680 m apart in a straight line. The actual trip length depends on traffic direction, turn restrictions and access roads.

## 02 | Jibhi to Shoja, Himachal Pradesh

**First drive** · A guest at a café wants a lift to a hostel in Shoja. Luggage adds mass. The climb tests low-speed torque and the return tests engine braking, visibility and grip. A tight meeting with an oncoming vehicle makes choosing a passing place part of the job. Test dry conditions first, then rain.

| Real reference | Evidence and purpose |
| --- | --- |
| H01 · Jibhi | [Mapped village](https://mapcarta.com/N5118693019) and [hillside homes photographed by Tanvi.sharmaaa](https://commons.wikimedia.org/wiki/File:Traditional_Houses_on_Jibhi_Hill.jpg). Vary the elevations of homes, timber verandas and rooflines. |
| Main Market | [Polka Cafe listing](https://www.cafewaala.in/cafes/jibhi/polka-cafe) describes a yellow frontage on NH 305. Verify the current exterior and a nearby pull-off. H02 is a different establishment. |
| H02 and H03 · Namaste Jibhi Cafe and Jibhi waterfall | [Guest-house listing](https://mapcarta.com/N9878557317) and [waterfall](https://mapcarta.com/N12872590090). Use the latter for orientation. Route vehicles only to a verified road access point. |
| H04 · Shoja | [Himachal Tourism](https://himachaltourism.gov.in/destination/unexplored/) and [valley view](https://himachaltourism.gov.in/wp-content/uploads/2019/04/Shoja-Kullu.jpg). Use layered wooded ridges, scattered homes and orchard clearings. |
| Hostel destination | [Zostel Shoja listing and gallery](https://www.hostelworld.com/hostels/p/327591/zostel-shoja-jibhi/), Building 8, NH 305, Shoja. H05 identifies [Ailyak Stays and Cafe](https://mapcarta.com/N12585065864), a separate property. |

The village markers are about 3.56 km apart in a straight line. Survey the winding road independently. First build a continuous section with a grade change, a bend and a place to stop. Keep any temporary garage explicitly fictional.

## 03 | Build from evidence

The accompanying Afterglow-Locations.geojson has nine WGS84 points with longitude first. Each points to a source and an OpenStreetMap feature. Positions represent a building or place. No vehicle stop, drivable line, slope, precise kerb or store entrance is verified. Business names are research references. Use original shop art and signs unless the intended use of supplied branding or imagery has been cleared.

1. Clip [OpenStreetMap regional extracts](https://download.geofabrik.de/asia/india.html) to each corridor. Preserve original IDs, snapshot date, one-way streets, turn restrictions, lane and surface tags, medians, buildings, bridges and footpaths. Mark missing attributes as estimates. Save a compact offline build for each area.
2. Use a separate local metre-based frame per region. Keep the conversion reversible. Use [Copernicus GLO-30](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM) for the broad mountain profile. Its surface includes trees and structures. Author and check the road height, slope transitions, shoulder and retaining walls separately.
3. Keep the building, entrance and vehicle stopping position as distinct records. Test approaches from both directions. Reject arrivals across a divider or on an inaccessible path. Compare three driver-height views against dated visual references. Report what is observed, inferred or fictional.
4. Record provenance and usage terms for each layer. Credit [© OpenStreetMap contributors](https://www.openstreetmap.org/copyright) and handle ODbL obligations for distributed data. Retain [attribution guidance](https://osmfoundation.org/wiki/Licence/Attribution_Guidelines). Review photo licences individually. Avoid deriving game assets from scraped [Google Maps Platform content](https://cloud.google.com/maps-platform/terms). No third-party photos are bundled here.

## 04 | Vehicle behaviour and repeatable checks

Godot is a candidate for the M2 Air with 8 GB RAM. [Godot's own documentation](https://docs.godotengine.org/en/stable/classes/class_vehiclebody3d.html) flags limitations of VehicleBody3D. Prototype a rigid chassis with wheel-specific contacts, springs, dampers, tyre slip, brake torque, drive torque and a shared limit for braking and cornering grip. For kerbs, compare swept wheel volumes or multiple contact samples with a single downward ray. [Project Chrono](https://api.projectchrono.org/wheeled_tire.html) describes why obstacle crossing needs special contact treatment.

| Test | What to measure |
| --- | --- |
| Brake from 30 and 60 km/h | On a flat test surface at constant 6 m/s² deceleration, braking alone takes approximately 5.79 and 23.15 m. This is a mathematical control case. Test wet grip, slopes, tyre loads and steering separately. [FHWA background](https://highways.dot.gov/safety/speed-management/guidelines-use-variable-speed-limit-systems-wet-weather/chapter-2-driver) |
| One wheel meets a kerb | Use synthetic 50 mm and 120 mm edges at several speeds and angles. Record wheel contact, compression, body roll, rebound and steering kick. A graze may scuff a rim. A harder impact may affect a tyre or alignment. Check that resting contact never keeps billing damage. [Michelin reference](https://www.michelin.co.uk/auto/advice/change-tyres/damaged-sidewall) |
| Bumper contact | With two 1,200 kg cars moving in line, no external impulse and no rebound, 40 and 30 km/h yield 35 km/h each and 2.31 kJ dissipated. At 40 and 10 km/h they leave at 25 km/h with 20.83 kJ dissipated. [Inelastic collision model](https://openstax.org/books/college-physics-2e/pages/8-5-inelastic-collisions-in-one-dimension) |
| Offset contact | Resolve the impulse at the actual contact point. Check rotation, tangential friction and each car’s velocity change. Log which components were hit. A scrape and a centred impact at the same speed must feel different. |
| Hill and repair | Stop on a grade, release the brake and measure rollback. Repeat laden. Introduce a known alignment fault, save and reload, then repair it. Steering should return to baseline while unrelated cosmetic damage remains. |

Dissipated energy is a useful benchmark. It cannot by itself predict peak force, panel deformation or repair cost. Tune component damage against evidence and label invented thresholds as game parameters. Separate cosmetic damage from handling changes. Develop a separate motorcycle balance, lean and braking model once the car gives repeatable results.

## 05 | Why the player comes back

Offer a passenger ride, a fragile delivery or unrestricted driving. Reward a clean pickup, smooth acceleration, a correct drop-off and preserved cargo. Always show the gross fare, bonus, fuel used, repair costs and take-home amount in simulated rupees. A cosmetic scratch can wait. A damaged wheel affects the next job. Let players recover with a basic loaner or roadside assistance if they cannot pay. Keep casual free drive available without permanent expenses.

Treat the tournament as a closed-road event. A pit stop trades elapsed time for tyres, fuel or repairs. Start with a short event where a pit stop is optional. Test that the trade-off matters without forcing a long stop every trip.

## First Codex milestone

Work in a separate game project. Keep the browser prototype untouched. Start with real map extraction and a reference comparison for both locations. Build one controllable car, a short continuous section in each area and a repeatable test scene. Prioritise the Mumbai pickup and one hill start before expanding the world. Use open-source tools and no paid APIs by default.

Return a playable build, launch instructions, a map of evidence gaps, a short driver-view recording from each road, physics logs and measured frame times and memory use on the available hardware. Label hardware and conditions. If a route is incomplete, report exactly where the data ends. Do not claim a full replica or validated crash simulation.
