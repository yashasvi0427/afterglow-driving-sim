# Initial cloud baseline

The packaged starter was tested on Linux x86_64 with Godot 4.7.2 stable using the headless display driver and 120 fixed physics ticks per simulated second.

| Check | Observed result |
| --- | --- |
| Project startup | Passed headless scene load |
| Reference data | 4 Mumbai points and 5 Himachal points |
| Approximate straight-line separation | M02–M03 681 m and H01–H04 3,558 m |
| Both boxes travelling at 40 and 30 km/h | Each left contact at 35.000 km/h. Total kinetic energy fell by 2.315 kJ. |
| Both boxes travelling at 40 and 10 km/h | Each left contact at 25.000 km/h. Total kinetic energy fell by 20.833 kJ. |

The contact fixture uses two 1,200 kg cubes moving along one axis. Gravity and linear drag are disabled. Rotation is locked and material bounce is zero. The test compares the measured result to an ideal, perfectly inelastic collision. This is an engine sanity check. Body deformation, tyre behaviour, road friction, peak forces and component damage remain untested. See [OpenStax on inelastic collisions](https://openstax.org/books/college-physics-2e/pages/8-5-inelastic-collisions-in-one-dimension).

No on-screen frame rate, Mac performance or route fidelity has been measured. The road network and physical car are still to be built. Baseline checks run offline. Acquiring additional geographic data depends on the development environment's network settings.
