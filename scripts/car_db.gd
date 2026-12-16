class_name CarDB
extends RefCounted
## Car specifications. To add a car: append one dictionary to CARS (see AI_GUIDE.txt).
## Lengths in metres, mass in kg, power = engine force per driven wheel (N), top = km/h.

## Sign of the local Z axis the vehicle drives toward when engine_force > 0 (verified by tools/sim_test.gd).
const FRONT_SIGN := 1.0   # VehicleBody3D drives toward +Z for positive engine_force (verified by tools/sim_test.gd)
## Multiplier so that steer_in > 0 turns right (verified by tools/sim_test.gd).
const STEER_SIGN := -1.0   # steer_in > 0 = right (verified by tools/sim_test.gd)
const REST_LEN := 0.18   # suspension rest length

const PAINTS := [
	Color(0.93, 0.93, 0.92), Color(0.70, 0.72, 0.75), Color(0.35, 0.36, 0.38),
	Color(0.08, 0.08, 0.09), Color(0.70, 0.10, 0.10), Color(0.12, 0.25, 0.60),
	Color(0.80, 0.72, 0.52),
]

const CARS := [
	{"id": "symbol", "name": "Renault Symbol", "ar": "رونو سامبول",
	 "L": 4.25, "W": 1.72, "low_h": 0.62, "clear": 0.16, "wr": 0.30, "wb": 0.61,
	 "cab0": 0.30, "cab1": 0.76, "cab_h": 0.55, "roof_f": 0.45, "roof_b": 0.35, "hood": 0.35, "trunk": 0.15, "bed": 0,
	 "mass": 1050.0, "power": 1500.0, "top": 175.0, "drive": "fwd", "stiff": 38.0},
	{"id": "doblo", "name": "Fiat Doblo", "ar": "فيات دوبلو",
	 "L": 4.15, "W": 1.72, "low_h": 0.62, "clear": 0.19, "wr": 0.31, "wb": 0.61,
	 "cab0": 0.28, "cab1": 0.99, "cab_h": 0.88, "roof_f": 0.28, "roof_b": 0.08, "hood": 0.30, "trunk": 0.03, "bed": 0,
	 "mass": 1250.0, "power": 1500.0, "top": 150.0, "drive": "fwd", "stiff": 36.0},
	{"id": "maruti", "name": "Suzuki Maruti 800", "ar": "سوزوكي ماروتي",
	 "L": 3.35, "W": 1.43, "low_h": 0.55, "clear": 0.15, "wr": 0.26, "wb": 0.62,
	 "cab0": 0.35, "cab1": 0.93, "cab_h": 0.50, "roof_f": 0.30, "roof_b": 0.20, "hood": 0.20, "trunk": 0.05, "bed": 0,
	 "mass": 650.0, "power": 950.0, "top": 130.0, "drive": "fwd", "stiff": 40.0},
	{"id": "p406", "name": "Peugeot 406", "ar": "بيجو 406",
	 "L": 4.55, "W": 1.76, "low_h": 0.62, "clear": 0.16, "wr": 0.31, "wb": 0.60,
	 "cab0": 0.31, "cab1": 0.75, "cab_h": 0.50, "roof_f": 0.50, "roof_b": 0.40, "hood": 0.40, "trunk": 0.20, "bed": 0,
	 "mass": 1300.0, "power": 1800.0, "top": 200.0, "drive": "fwd", "stiff": 38.0},
	{"id": "p308", "name": "Peugeot 308", "ar": "بيجو 308",
	 "L": 4.25, "W": 1.80, "low_h": 0.62, "clear": 0.16, "wr": 0.32, "wb": 0.62,
	 "cab0": 0.30, "cab1": 0.97, "cab_h": 0.55, "roof_f": 0.50, "roof_b": 0.15, "hood": 0.35, "trunk": 0.02, "bed": 0,
	 "mass": 1250.0, "power": 1900.0, "top": 205.0, "drive": "fwd", "stiff": 38.0},
	{"id": "golf7", "name": "VW Golf 7", "ar": "فولكسفاغن غولف 7",
	 "L": 4.26, "W": 1.80, "low_h": 0.60, "clear": 0.15, "wr": 0.32, "wb": 0.62,
	 "cab0": 0.31, "cab1": 0.97, "cab_h": 0.55, "roof_f": 0.45, "roof_b": 0.12, "hood": 0.30, "trunk": 0.02, "bed": 0,
	 "mass": 1300.0, "power": 2100.0, "top": 220.0, "drive": "fwd", "stiff": 40.0},
	{"id": "accent", "name": "Hyundai Accent", "ar": "هيونداي أكسنت",
	 "L": 4.40, "W": 1.70, "low_h": 0.62, "clear": 0.16, "wr": 0.30, "wb": 0.61,
	 "cab0": 0.31, "cab1": 0.75, "cab_h": 0.52, "roof_f": 0.45, "roof_b": 0.35, "hood": 0.35, "trunk": 0.18, "bed": 0,
	 "mass": 1100.0, "power": 1600.0, "top": 180.0, "drive": "fwd", "stiff": 38.0},
	{"id": "logan", "name": "Dacia Logan", "ar": "داسيا لوغان",
	 "L": 4.35, "W": 1.74, "low_h": 0.64, "clear": 0.19, "wr": 0.31, "wb": 0.61,
	 "cab0": 0.30, "cab1": 0.78, "cab_h": 0.55, "roof_f": 0.40, "roof_b": 0.25, "hood": 0.30, "trunk": 0.08, "bed": 0,
	 "mass": 1050.0, "power": 1500.0, "top": 170.0, "drive": "fwd", "stiff": 36.0},
	{"id": "clio4", "name": "Renault Clio 4", "ar": "رونو كليو 4",
	 "L": 4.06, "W": 1.73, "low_h": 0.60, "clear": 0.16, "wr": 0.30, "wb": 0.63,
	 "cab0": 0.30, "cab1": 0.96, "cab_h": 0.55, "roof_f": 0.42, "roof_b": 0.14, "hood": 0.30, "trunk": 0.02, "bed": 0,
	 "mass": 1050.0, "power": 1700.0, "top": 190.0, "drive": "fwd", "stiff": 40.0},
	{"id": "hilux", "name": "Toyota Hilux", "ar": "تويوتا هيلوكس",
	 "L": 5.30, "W": 1.85, "low_h": 0.85, "clear": 0.28, "wr": 0.38, "wb": 0.57,
	 "cab0": 0.20, "cab1": 0.55, "cab_h": 0.65, "roof_f": 0.35, "roof_b": 0.20, "hood": 0.35, "trunk": 0.02, "bed": 1,
	 "mass": 1900.0, "power": 2400.0, "top": 175.0, "drive": "awd", "stiff": 34.0},
]
