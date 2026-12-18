--!strict
-- Studio command bar, Edit mode. Select only the newly imported GLB model.
-- Payload generated from modules.json. This is an offline installer, not game code.
local data = game:GetService("HttpService"):JSONDecode([=[
{"groups":["Facade","Windows","Balconies","Signs","Roof"],"palette":{"Brick":["904f40","Brick"],"Kiln":["713e34","Brick"],"Oxide":["b36246","Brick"],"Plaster":["c3a47e","Concrete"],"Stain":["a38263","Concrete"],"Stone":["dbc39d","Concrete"],"Ash":["91806b","Slate"],"Base":["706658","Slate"],"Iron":["232a2b","Metal"],"Rust":["473735","CorrodedMetal"],"Verde":["365854","WoodPlanks"],"Teal":["1f3839","Wood"],"Trim":["efe0b8","Wood"],"Pane":["223440","Glass"],"Amber":["b97a43","Glass"],"Ruby":["762b30","Metal"],"Gold":["bd8547","Metal"],"Glow":["ffb757","Neon"],"Tube":["ff4150","Neon"],"Ice":["98eafa","Neon"],"Pitch":["403e41","Slate"],"Black":["151b20","Metal"]},"meshes":{"FQ_Facade_Brick0":["Facade","Brick",0,0,22.5,42,36,45,120],
"FQ_Facade_Base0":["Facade","Base",0,0,22.0575,42.84,36.84,44.165,360],
"FQ_Facade_Ash0":["Facade","Ash",0,0,22.2775,42.91,36.91,43.645,1872],
"FQ_Facade_Black0":["Facade","Black",13.79,-10.79,6.7,11.58,11.58,13.45,24],
"FQ_Facade_Teal0":["Facade","Teal",14.89566,-11.89566,21.5975,12.56132,12.56132,43.035,336],
"FQ_Facade_Amber0":["Facade","Amber",15.01902,-12.01902,7.71,12.38804,12.38804,8.42,144],
"FQ_Facade_Verde0":["Facade","Verde",14.3675,-11.3675,1.74,11.005,11.005,2.24,48],
"FQ_Facade_Gold0":["Facade","Gold",14.86031,-11.86031,20.03075,12.90062,12.90062,40.0615,408],
"FQ_Facade_Tube0":["Facade","Tube",14.7735,-11.7735,5.61375,12.813,12.813,10.9075,72],
"FQ_Facade_Ruby0":["Facade","Ruby",14.625,-11.625,12.26,13,13,2.34,24],
"FQ_Facade_Stone0":["Facade","Stone",0.1,-0.1,22.05,43.28,37.28,44.1,312],
"FQ_Windows_Black0":["Windows","Black",0,0,24.275,42.318,36.318,37.71,624],
"FQ_Windows_Pane0":["Windows","Pane",0,0,24.275,42.387,36.387,37.28,384],
"FQ_Windows_Teal0":["Windows","Teal",0,0,24.23,42.775,36.775,37.64,3336],
"FQ_Windows_Gold0":["Windows","Gold",0.75625,-1.25625,9.075,41.1625,34.1625,7.3,252],
"FQ_Windows_Iron0":["Windows","Iron",0,0,20.82325,43.548,37.548,33.3165,8436],
"FQ_Windows_Brick0":["Windows","Brick",0,0,28.2799,42.83,36.83,31.51077,1872],
"FQ_Windows_Kiln0":["Windows","Kiln",0,0,28.29518,42.83,36.83,31.2747,1248],
"FQ_Windows_Oxide0":["Windows","Oxide",0,0,28.2799,42.83,36.83,31.51077,1872],
"FQ_Windows_Stone0":["Windows","Stone",0,0,24.62,43.84,37.84,38.96,3120],
"FQ_Windows_Ash0":["Windows","Ash",0,0,24.35,43.288,37.288,38.86,2868],
"FQ_Windows_Rust0":["Windows","Rust",0,0,20.4,43.5,37.5,31.21,1248],
"FQ_Windows_Glow0":["Windows","Glow",0.8075,-1.3075,12.28,41.025,34.025,0.09,84],
"FQ_Windows_Trim0":["Windows","Trim",0,0,24.275,42.696,36.696,37.73,2700],
"FQ_Windows_Verde0":["Windows","Verde",0,0,32.27275,42.702,36.702,21.1615,576],
"FQ_Windows_Amber0":["Windows","Amber",0,0,24.275,42.387,36.387,37.28,240],
"FQ_Facade_Kiln0":["Facade","Kiln",0,-0.0775,22.5,42.41,36.565,45,1932],
"FQ_Facade_Stain0":["Facade","Stain",0,0,29.17,42.118,36.118,27.712,4320],
"FQ_Facade_Plaster0":["Facade","Plaster",0,0,29.17,42.19,36.19,27.711,4320],
"FQ_Facade_Rust0":["Facade","Rust",0,0,22.16,43.116,37.116,44.15,96],
"FQ_Facade_Iron0":["Facade","Iron",0,0,22.45,43.18,37.18,41.67,672],
"FQ_Facade_Oxide0":["Facade","Oxide",0,0,25.04,42.091,36.091,18.12,288],
"FQ_Roof_Teal0":["Roof","Teal",0.01655,-0.01655,44.37,42.99309,36.99309,0.6,144],
"FQ_Roof_Stone0":["Roof","Stone",0.01558,-0.01558,45.6625,43.79116,37.79116,2.815,1980],
"FQ_Roof_Ash0":["Roof","Ash",0.01522,-0.01522,46.2575,44.09044,38.09044,2.535,168],
"FQ_Roof_Kiln0":["Roof","Kiln",0.01744,-0.01744,46,42.25488,36.25488,1.66,144],
"FQ_Facade_Pane0":["Facade","Pane",18.14684,-15.14684,32.5,6.1324,6.1324,20.84,192],
"FQ_Roof_Pitch0":["Roof","Pitch",0.04033,-0.04033,44.75,42.08066,36.08066,0.64,120],
"FQ_Roof_Brick0":["Roof","Brick",-3,-1,46.19,24.5,20.5,2.26,24],
"FQ_Roof_Black0":["Roof","Black",-3,-1,46.47425,24,20,2.3515,168],
"FQ_Roof_Base0":["Roof","Base",-5,8,45.89,11,3.7,1.63,24],
"FQ_Roof_Iron0":["Roof","Iron",-5,8,46.76,11.21,3.87,0.23,24],
"FQ_Balconies_Iron0":["Balconies","Iron",8.52896,-12.55449,22.49,34.04208,20.09312,44.98,15000],
"FQ_Balconies_Iron1":["Balconies","Iron",23.81501,-0.60219,23.929,6.74999,36.31438,46.612,2508],
"FQ_Balconies_Verde0":["Balconies","Verde",9.55052,-13.55052,28.85,32.10105,18.10105,30.5,360],
"FQ_Balconies_Gold0":["Balconies","Gold",9.56048,-13.56048,28.81,32.12095,18.12095,30.503,1008],
"FQ_Balconies_Rust0":["Balconies","Rust",10.28775,-2.78043,23.38292,33.7255,39.72086,46.76583,1584],
"FQ_Balconies_Glow0":["Balconies","Glow",9.70885,-13.70592,28.53,31.92639,17.93225,30.60223,2376],
"FQ_Signs_Ruby0":["Signs","Ruby",20.4033,-17.4033,12.04,10.88796,10.88796,2.29,96],
"FQ_Signs_Gold0":["Signs","Gold",20.56373,-10.22846,19.97,11.17254,25.38692,18.23,264],
"FQ_Signs_Tube0":["Signs","Tube",9.68914,-17.50442,12.05,32.62577,10.99522,2.285,408],
"FQ_Signs_Glow0":["Signs","Glow",10.04983,-17.6803,12.05,31.94715,10.68621,1.897,756],
"FQ_Signs_Iron0":["Signs","Iron",23.5875,2,21.48,5.185,0.73,15.2,36],
"FQ_Signs_Rust0":["Signs","Rust",22.3,2,20.86,2.62,0.17,12.95,24],
"FQ_Signs_Teal0":["Signs","Teal",24.35,2,21.48,3.37,0.863,14.81,24],
"FQ_Signs_Ice0":["Signs","Ice",24.35,1.551,21.48,3.105,0.088,14.28,24],
"FQ_Signs_Black0":["Signs","Black",4.1,-21.36,12.16864,21.22136,0.044,1.12119,360]},"solids":[["Facade","Masonry",-6.44,-17.93,6.8,29.12,0.14,13.6,0,0,0],
["Facade","Masonry",14.44,-17.93,6.8,1.12,0.14,13.6,0,0,0],
["Facade","Entrance",11,-16.6,6,5.85,0.4,12,0,0,0],
["Facade","Threshold",11,-17.39,0.19,5.8,2.7,0.38,0,0,0],
["Facade","Masonry",-3,-17.93,29.3,36,0.14,31.4,0,0,0],
["Facade","WallCore",-3,-15.93,22.5,36,0.7,45,0,0,0],
["Facade","Ledge_Belt",-6.44,-17.541,5.34,29.12,1.682,0.32,0,0,1],
["Facade","Ledge_Belt",14.44,-17.541,5.34,1.12,1.682,0.32,0,0,1],
["Facade","Ledge_Belt",-3,-17.541,21.34,36,1.682,0.32,0,0,1],
["Facade","Ledge_Belt",-3,-17.541,36.34,36,1.682,0.32,0,0,1],
["Facade","Ledge_Belt",-3,-17.62,13.54,36,1.84,0.32,0,0,1],
["Facade","Ledge_Belt",-3,-17.62,28.79,36,1.84,0.32,0,0,1],
["Facade","Ledge_Belt",-3,-17.62,43.94,36,1.84,0.32,0,0,1],
["Windows","Ledge_Sill",-17,-17.81,5.32,6.23,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-17,-17.66,13.54,6.43,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-19.505,-18.29,4.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-14.495,-18.29,4.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Sill",-17,-17.81,21.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-17,-17.66,28.79,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-18.465,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-15.535,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-17,-18.73,22.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",-17,-17.81,36.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-17,-17.66,43.94,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-18.465,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-15.535,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-17,-18.73,37.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",-10,-17.81,5.32,6.23,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-10,-17.66,13.54,6.43,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-12.505,-18.29,4.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-7.495,-18.29,4.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Sill",-10,-17.81,21.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-10,-17.66,28.79,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-11.465,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-8.535,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-10,-18.73,22.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",-10,-17.81,36.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-10,-17.66,43.94,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-11.465,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-8.535,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-10,-18.73,37.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",-3,-17.81,5.32,6.23,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-3,-17.66,13.54,6.43,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-5.505,-18.29,4.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-0.495,-18.29,4.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Sill",-3,-17.81,21.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-3,-17.66,28.79,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-4.465,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-1.535,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-3,-18.73,22.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",-3,-17.81,36.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",-3,-17.66,43.94,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",-4.465,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-1.535,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",-3,-18.73,37.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",4,-17.81,5.32,6.23,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",4,-17.66,13.54,6.43,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",1.495,-18.29,4.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",6.505,-18.29,4.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Sill",4,-17.81,21.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",4,-17.66,28.79,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",2.535,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",5.465,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",4,-18.73,22.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",4,-17.81,36.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",4,-17.66,43.94,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",2.535,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",5.465,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",4,-18.73,37.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",11,-17.81,21.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",11,-17.66,28.79,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",9.535,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",12.465,-18.29,20.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",11,-18.73,22.43,3.57,0.086,0.103,0,0,1],
["Windows","Ledge_Sill",11,-17.81,36.32,4.15,2.22,0.36,0,0,1],
["Windows","Ledge_Lintel",11,-17.66,43.94,4.35,1.92,0.32,0,0,1],
["Windows","Ledge_Bracket",9.535,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",12.465,-18.29,35.64,0.18,0.58,0.95,0,0,1],
["Windows","Ledge_Bracket",11,-18.73,37.43,3.57,0.086,0.103,0,0,1],
["Roof","Ledge_Cornice",-3,-17.75,44.96,36,2.56,0.51,0,0,1],
["Roof","Ledge_Parapet",-3,-17.76,46.1,36,1.29,1.95,0,0,1],
["Facade","Masonry",20.93,-11.44,6.8,1.12,0.14,13.6,1.5708,0,0],
["Facade","Masonry",20.93,6.44,6.8,23.12,0.14,13.6,1.5708,0,0],
["Facade","Entrance",19.6,-8,6,5.85,0.4,12,1.5708,0,0],
["Facade","Threshold",20.39,-8,0.19,5.8,2.7,0.38,1.5708,0,0],
["Facade","Masonry",20.93,3,29.3,30,0.14,31.4,1.5708,0,0],
["Facade","WallCore",18.93,3,22.5,30,0.7,45,1.5708,0,0],
["Facade","Ledge_Belt",20.541,-11.44,5.34,1.12,1.682,0.32,1.5708,0,1],
["Facade","Ledge_Belt",20.541,6.44,5.34,23.12,1.682,0.32,1.5708,0,1],
["Facade","Ledge_Belt",20.541,3,21.34,30,1.682,0.32,1.5708,0,1],
["Facade","Ledge_Belt",20.541,3,36.34,30,1.682,0.32,1.5708,0,1],
["Facade","Ledge_Belt",20.62,3,13.54,30,1.84,0.32,1.5708,0,1],
["Facade","Ledge_Belt",20.62,3,28.79,30,1.84,0.32,1.5708,0,1],
["Facade","Ledge_Belt",20.62,3,43.94,30,1.84,0.32,1.5708,0,1],
["Windows","Ledge_Sill",20.81,-8,21.32,4.15,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,-8,28.79,4.35,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,-9.465,20.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,-6.535,20.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.73,-8,22.43,3.57,0.086,0.103,1.5708,0,1],
["Windows","Ledge_Sill",20.81,-8,36.32,4.15,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,-8,43.94,4.35,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,-9.465,35.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,-6.535,35.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.73,-8,37.43,3.57,0.086,0.103,1.5708,0,1],
["Windows","Ledge_Sill",20.81,-1,5.32,6.23,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,-1,13.54,6.43,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,-3.505,4.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,1.505,4.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Sill",20.81,-1,21.32,4.15,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,-1,28.79,4.35,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,-2.465,20.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,0.465,20.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.73,-1,22.43,3.57,0.086,0.103,1.5708,0,1],
["Windows","Ledge_Sill",20.81,-1,36.32,4.15,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,-1,43.94,4.35,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,-2.465,35.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,0.465,35.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.73,-1,37.43,3.57,0.086,0.103,1.5708,0,1],
["Windows","Ledge_Sill",20.81,6,5.32,6.23,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,6,13.54,6.43,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,3.495,4.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,8.505,4.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Sill",20.81,6,21.32,4.15,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,6,28.79,4.35,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,4.535,20.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,7.465,20.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.73,6,22.43,3.57,0.086,0.103,1.5708,0,1],
["Windows","Ledge_Sill",20.81,6,36.32,4.15,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,6,43.94,4.35,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,4.535,35.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,7.465,35.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.73,6,37.43,3.57,0.086,0.103,1.5708,0,1],
["Windows","Ledge_Sill",20.81,13,5.32,6.23,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,13,13.54,6.43,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,10.495,4.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,15.505,4.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Sill",20.81,13,21.32,4.15,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,13,28.79,4.35,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,11.535,20.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,14.465,20.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.73,13,22.43,3.57,0.086,0.103,1.5708,0,1],
["Windows","Ledge_Sill",20.81,13,36.32,4.15,2.22,0.36,1.5708,0,1],
["Windows","Ledge_Lintel",20.66,13,43.94,4.35,1.92,0.32,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,11.535,35.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.29,14.465,35.64,0.18,0.58,0.95,1.5708,0,1],
["Windows","Ledge_Bracket",21.73,13,37.43,3.57,0.086,0.103,1.5708,0,1],
["Roof","Ledge_Cornice",20.75,3,44.96,30,2.56,0.51,1.5708,0,1],
["Roof","Ledge_Parapet",20.76,3,46.1,30,1.29,1.95,1.5708,0,1],
["Facade","Masonry",0,17.93,6.8,42,0.14,13.6,3.14159,0,0],
["Facade","Masonry",0,17.93,29.3,42,0.14,31.4,3.14159,0,0],
["Facade","WallCore",0,15.93,22.5,42,0.7,45,3.14159,0,0],
["Facade","Ledge_Belt",0,17.541,5.34,42,1.682,0.32,3.14159,0,1],
["Facade","Ledge_Belt",0,17.541,21.34,42,1.682,0.32,3.14159,0,1],
["Facade","Ledge_Belt",0,17.541,36.34,42,1.682,0.32,3.14159,0,1],
["Facade","Ledge_Belt",0,17.62,13.54,42,1.84,0.32,3.14159,0,1],
["Facade","Ledge_Belt",0,17.62,28.79,42,1.84,0.32,3.14159,0,1],
["Facade","Ledge_Belt",0,17.62,43.94,42,1.84,0.32,3.14159,0,1],
["Windows","Ledge_Sill",16,17.81,5.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",16,17.66,13.54,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",17.465,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",14.535,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",16,18.73,6.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",16,17.81,21.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",16,17.66,28.79,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",17.465,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",14.535,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",16,18.73,22.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",16,17.81,36.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",16,17.66,43.94,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",17.465,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",14.535,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",16,18.73,37.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",8,17.81,5.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",8,17.66,13.54,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",9.465,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",6.535,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",8,18.73,6.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",8,17.81,21.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",8,17.66,28.79,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",9.465,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",6.535,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",8,18.73,22.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",8,17.81,36.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",8,17.66,43.94,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",9.465,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",6.535,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",8,18.73,37.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",0,17.81,5.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",0,17.66,13.54,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",1.465,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-1.465,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",0,18.73,6.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",0,17.81,21.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",0,17.66,28.79,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",1.465,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-1.465,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",0,18.73,22.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",0,17.81,36.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",0,17.66,43.94,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",1.465,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-1.465,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",0,18.73,37.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",-8,17.81,5.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",-8,17.66,13.54,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",-6.535,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-9.465,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-8,18.73,6.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",-8,17.81,21.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",-8,17.66,28.79,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",-6.535,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-9.465,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-8,18.73,22.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",-8,17.81,36.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",-8,17.66,43.94,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",-6.535,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-9.465,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-8,18.73,37.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",-16,17.81,5.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",-16,17.66,13.54,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",-14.535,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-17.465,18.29,4.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-16,18.73,6.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",-16,17.81,21.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",-16,17.66,28.79,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",-14.535,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-17.465,18.29,20.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-16,18.73,22.43,3.57,0.086,0.103,3.14159,0,1],
["Windows","Ledge_Sill",-16,17.81,36.32,4.15,2.22,0.36,3.14159,0,1],
["Windows","Ledge_Lintel",-16,17.66,43.94,4.35,1.92,0.32,3.14159,0,1],
["Windows","Ledge_Bracket",-14.535,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-17.465,18.29,35.64,0.18,0.58,0.95,3.14159,0,1],
["Windows","Ledge_Bracket",-16,18.73,37.43,3.57,0.086,0.103,3.14159,0,1],
["Roof","Ledge_Cornice",0,17.75,44.96,42,2.56,0.51,3.14159,0,1],
["Roof","Ledge_Parapet",0,17.76,46.1,42,1.29,1.95,3.14159,0,1],
["Facade","Masonry",-20.93,0,6.8,36,0.14,13.6,-1.5708,0,0],
["Facade","Masonry",-20.93,0,29.3,36,0.14,31.4,-1.5708,0,0],
["Facade","WallCore",-18.93,0,22.5,36,0.7,45,-1.5708,0,0],
["Facade","Ledge_Belt",-20.541,0,5.34,36,1.682,0.32,-1.5708,0,1],
["Facade","Ledge_Belt",-20.541,0,21.34,36,1.682,0.32,-1.5708,0,1],
["Facade","Ledge_Belt",-20.541,0,36.34,36,1.682,0.32,-1.5708,0,1],
["Facade","Ledge_Belt",-20.62,0,13.54,36,1.84,0.32,-1.5708,0,1],
["Facade","Ledge_Belt",-20.62,0,28.79,36,1.84,0.32,-1.5708,0,1],
["Facade","Ledge_Belt",-20.62,0,43.94,36,1.84,0.32,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,13.5,5.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,13.5,13.54,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,14.965,4.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,12.035,4.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,13.5,6.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,13.5,21.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,13.5,28.79,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,14.965,20.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,12.035,20.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,13.5,22.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,13.5,36.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,13.5,43.94,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,14.965,35.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,12.035,35.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,13.5,37.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,4.5,5.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,4.5,13.54,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,5.965,4.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,3.035,4.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,4.5,6.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,4.5,21.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,4.5,28.79,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,5.965,20.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,3.035,20.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,4.5,22.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,4.5,36.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,4.5,43.94,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,5.965,35.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,3.035,35.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,4.5,37.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,-4.5,5.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,-4.5,13.54,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-3.035,4.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-5.965,4.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,-4.5,6.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,-4.5,21.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,-4.5,28.79,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-3.035,20.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-5.965,20.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,-4.5,22.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,-4.5,36.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,-4.5,43.94,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-3.035,35.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-5.965,35.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,-4.5,37.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,-13.5,5.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,-13.5,13.54,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-12.035,4.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-14.965,4.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,-13.5,6.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,-13.5,21.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,-13.5,28.79,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-12.035,20.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-14.965,20.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,-13.5,22.43,3.57,0.086,0.103,-1.5708,0,1],
["Windows","Ledge_Sill",-20.81,-13.5,36.32,4.15,2.22,0.36,-1.5708,0,1],
["Windows","Ledge_Lintel",-20.66,-13.5,43.94,4.35,1.92,0.32,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-12.035,35.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.29,-14.965,35.64,0.18,0.58,0.95,-1.5708,0,1],
["Windows","Ledge_Bracket",-21.73,-13.5,37.43,3.57,0.086,0.103,-1.5708,0,1],
["Roof","Ledge_Cornice",-20.75,0,44.96,36,2.56,0.51,-1.5708,0,1],
["Roof","Ledge_Parapet",-20.76,0,46.1,36,1.29,1.95,-1.5708,0,1],
["Facade","CornerWall",15.53615,-17.44366,22.5,1.2319,1.08,45,0.09817,0,0],
["Roof","Ledge_Cornice",15.5636,-17.72231,44.96,1.3119,2.56,0.51,0.09817,0,1],
["Roof","Ledge_Parapet",15.56458,-17.73226,46.1,1.3119,1.29,1.95,0.09817,0,1],
["Facade","CornerWall",16.58786,-17.23446,22.5,1.2319,1.08,45,0.29452,0,0],
["Roof","Ledge_Cornice",16.66914,-17.50241,44.96,1.3119,2.56,0.51,0.29452,0,1],
["Roof","Ledge_Parapet",16.67204,-17.51198,46.1,1.3119,1.29,1.95,0.29452,0,1],
["Facade","CornerWall",17.57854,-16.82411,22.5,1.2319,1.08,45,0.49087,0,0],
["Roof","Ledge_Cornice",17.71053,-17.07105,44.96,1.3119,2.56,0.51,0.49087,0,1],
["Roof","Ledge_Parapet",17.71525,-17.07987,46.1,1.3119,1.29,1.95,0.49087,0,1],
["Facade","CornerWall",18.47013,-16.22837,22.5,1.2319,1.08,45,0.68722,0,0],
["Roof","Ledge_Cornice",18.64776,-16.44481,44.96,1.3119,2.56,0.51,0.68722,0,1],
["Roof","Ledge_Parapet",18.65411,-16.45254,46.1,1.3119,1.29,1.95,0.68722,0,1],
["Facade","CornerWall",19.22837,-15.47013,22.5,1.2319,1.08,45,0.88357,0,0],
["Roof","Ledge_Cornice",19.44481,-15.64776,44.96,1.3119,2.56,0.51,0.88357,0,1],
["Roof","Ledge_Parapet",19.45254,-15.65411,46.1,1.3119,1.29,1.95,0.88357,0,1],
["Facade","CornerWall",19.82411,-14.57854,22.5,1.2319,1.08,45,1.07992,0,0],
["Roof","Ledge_Cornice",20.07105,-14.71053,44.96,1.3119,2.56,0.51,1.07992,0,1],
["Roof","Ledge_Parapet",20.07987,-14.71525,46.1,1.3119,1.29,1.95,1.07992,0,1],
["Facade","CornerWall",20.23446,-13.58786,22.5,1.2319,1.08,45,1.27627,0,0],
["Roof","Ledge_Cornice",20.50241,-13.66914,44.96,1.3119,2.56,0.51,1.27627,0,1],
["Roof","Ledge_Parapet",20.51198,-13.67204,46.1,1.3119,1.29,1.95,1.27627,0,1],
["Facade","CornerWall",20.44366,-12.53615,22.5,1.2319,1.08,45,1.47262,0,0],
["Roof","Ledge_Cornice",20.72231,-12.5636,44.96,1.3119,2.56,0.51,1.47262,0,1],
["Roof","Ledge_Parapet",20.73226,-12.56458,46.1,1.3119,1.29,1.95,1.47262,0,1],
["Roof","RoofDeck",-3,0,44.75,36,36,0.64,0,0,1],
["Roof","RoofDeck",18,3,44.75,6,30,0.64,0,0,1],
["Roof","RoofDeck",15.29405,-14.98555,44.75,1.22,6.1,0.64,0.09817,0,1],
["Roof","RoofDeck",15.87085,-14.87082,44.75,1.22,6.1,0.64,0.29452,0,1],
["Roof","RoofDeck",16.41419,-14.64576,44.75,1.22,6.1,0.64,0.49087,0,1],
["Roof","RoofDeck",16.90318,-14.31903,44.75,1.22,6.1,0.64,0.68722,0,1],
["Roof","RoofDeck",17.31903,-13.90318,44.75,1.22,6.1,0.64,0.88357,0,1],
["Roof","RoofDeck",17.64576,-13.41419,44.75,1.22,6.1,0.64,1.07992,0,1],
["Roof","RoofDeck",17.87082,-12.87085,44.75,1.22,6.1,0.64,1.27627,0,1],
["Roof","RoofDeck",17.98555,-12.29405,44.75,1.22,6.1,0.64,1.47262,0,1],
["Roof","Chimney",-14,-10,46.23,2.73,2.73,2.45,0,0,1],
["Roof","Chimney",8,8,46.23,2.73,2.73,2.45,0,0,1],
["Roof","AirHandler",-8,8,45.94,5,3.7,1.74,0,0,1],
["Roof","AirHandler",-2,8,45.94,5,3.7,1.74,0,0,1],
["Balconies","Ledge_Balcony",4.25,-20.275,13.44,21.5,4.55,0.52,0,0,1],
["Balconies","Ledge_Balcony",4.25,-20.275,28.69,21.5,4.55,0.52,0,0,1],
["Balconies","Ledge_Balcony",4.25,-20.275,43.84,21.5,4.55,0.52,0,0,1],
["Balconies","Ledge_Balcony",23.275,-8.25,13.44,7.5,4.55,0.52,1.5708,0,1],
["Balconies","Ledge_Balcony",23.275,-8.25,28.69,7.5,4.55,0.52,1.5708,0,1],
["Balconies","Ledge_Balcony",23.275,-8.25,43.84,7.5,4.55,0.52,1.5708,0,1],
["Balconies","Ledge_Balcony",15.81109,-20.23515,13.44,2.07817,4.55,0.52,0.09817,0,1],
["Balconies","Ledge_Balcony",15.81109,-20.23515,28.69,2.07817,4.55,0.52,0.09817,0,1],
["Balconies","Ledge_Balcony",15.81109,-20.23515,43.84,2.07817,4.55,0.52,0.09817,0,1],
["Balconies","Ledge_Balcony",17.40211,-19.91868,13.44,2.07817,4.55,0.52,0.29452,0,1],
["Balconies","Ledge_Balcony",17.40211,-19.91868,28.69,2.07817,4.55,0.52,0.29452,0,1],
["Balconies","Ledge_Balcony",17.40211,-19.91868,43.84,2.07817,4.55,0.52,0.29452,0,1],
["Balconies","Ledge_Balcony",18.90081,-19.2979,13.44,2.07817,4.55,0.52,0.49087,0,1],
["Balconies","Ledge_Balcony",18.90081,-19.2979,28.69,2.07817,4.55,0.52,0.49087,0,1],
["Balconies","Ledge_Balcony",18.90081,-19.2979,43.84,2.07817,4.55,0.52,0.49087,0,1],
["Balconies","Ledge_Balcony",20.24961,-18.39666,13.44,2.07817,4.55,0.52,0.68722,0,1],
["Balconies","Ledge_Balcony",20.24961,-18.39666,28.69,2.07817,4.55,0.52,0.68722,0,1],
["Balconies","Ledge_Balcony",20.24961,-18.39666,43.84,2.07817,4.55,0.52,0.68722,0,1],
["Balconies","Ledge_Balcony",21.39666,-17.2496,13.44,2.07817,4.55,0.52,0.88357,0,1],
["Balconies","Ledge_Balcony",21.39666,-17.2496,28.69,2.07817,4.55,0.52,0.88357,0,1],
["Balconies","Ledge_Balcony",21.39666,-17.2496,43.84,2.07817,4.55,0.52,0.88357,0,1],
["Balconies","Ledge_Balcony",22.2979,-15.90081,13.44,2.07817,4.55,0.52,1.07992,0,1],
["Balconies","Ledge_Balcony",22.2979,-15.90081,28.69,2.07817,4.55,0.52,1.07992,0,1],
["Balconies","Ledge_Balcony",22.2979,-15.90081,43.84,2.07817,4.55,0.52,1.07992,0,1],
["Balconies","Ledge_Balcony",22.91868,-14.40211,13.44,2.07817,4.55,0.52,1.27627,0,1],
["Balconies","Ledge_Balcony",22.91868,-14.40211,28.69,2.07817,4.55,0.52,1.27627,0,1],
["Balconies","Ledge_Balcony",22.91868,-14.40211,43.84,2.07817,4.55,0.52,1.27627,0,1],
["Balconies","Ledge_Balcony",23.23515,-12.81109,13.44,2.07817,4.55,0.52,1.47262,0,1],
["Balconies","Ledge_Balcony",23.23515,-12.81109,28.69,2.07817,4.55,0.52,1.47262,0,1],
["Balconies","Ledge_Balcony",23.23515,-12.81109,43.84,2.07817,4.55,0.52,1.47262,0,1],
["Balconies","Ledge_Balcony",23,12,13.53,10.8,4,0.34,1.5708,0,1],
["Balconies","StairRun",26.08,12,21.35,17.72,2.2,0.24,1.5708,1.03764,0],
["Balconies","Ledge_Balcony",26.02,7.25,13.555,1.61,2.19,0.29,1.5708,0,1],
["Balconies","Ledge_Balcony",26.02,16.75,13.555,1.61,2.19,0.29,1.5708,0,1],
["Balconies","Ledge_Balcony",23,12,28.78,10.8,4,0.34,1.5708,0,1],
["Balconies","StairRun",26.08,12,36.6,17.72,2.2,0.24,1.5708,2.10395,0],
["Balconies","Ledge_Balcony",26.02,7.25,28.805,1.61,2.19,0.29,1.5708,0,1],
["Balconies","Ledge_Balcony",26.02,16.75,28.805,1.61,2.19,0.29,1.5708,0,1],
["Balconies","Ledge_Balcony",23,12,43.93,10.8,4,0.34,1.5708,0,1],
["Balconies","Ledge_Balcony",26.02,7.25,43.955,1.61,2.19,0.29,1.5708,0,1],
["Balconies","Ledge_Balcony",26.02,16.75,43.955,1.61,2.19,0.29,1.5708,0,1],
["Balconies","AccessLadder",24.64,7.36,6.85,1.25,0.24,13.7,1.5708,0,0]],"lights":[[11,-18.89,9.8,"Tube",10,1.35],
[21.89,-8,9.8,"Tube",10,1.35],
[17.98993,-21.85649,10.46,"Glow",12,1.4],
[24.85649,-14.98993,10.46,"Glow",12,1.4],
[-17,-19.55,10.87,"Glow",7,0.6],
[-10,-19.55,10.87,"Glow",7,0.6],
[-3,-19.55,10.87,"Glow",7,0.6],
[4,-19.55,10.87,"Glow",7,0.6]]}
]=])
local dest=workspace.CityBlockout.Buildings
assert(not dest:FindFirstChild('FrenchQuarterCorner'))
local selection=game:GetService("Selection"):Get()
assert(#selection==1 and selection[1]:IsA('Model'),"Select the imported FrenchQuarterCorner model")
local source=selection[1]
assert(source.Parent==workspace and source.Name:match('^FrenchQuarterCorner'),"Expected a fresh GLB import in Workspace")
for _,p in source:GetDescendants() do
 if p:IsA('BasePart') then assert(p:IsA("MeshPart") and p.Name:match("^FQ_"),"Unexpected part") end
end
local origin=CFrame.new(-70,0,-73)
local function loc(x:number,y:number,z:number,a:number?,p:number?)
 return origin*CFrame.new(x,z,-y)*CFrame.Angles(0,a or 0,0)*CFrame.Angles(0,0,p or 0)
end
local tags=game:GetService("CollectionService")
local model=Instance.new('Model')
model.Name="FrenchQuarterCorner"
model.WorldPivot=origin
local groups:{[string]:Model}={}
for _,key in data.groups do
 local m=Instance.new("Model")
 m.Name=key m.Parent=model m.WorldPivot=origin groups[key]=m
end
local visual=0
local seen={}
for _,p in source:GetDescendants() do
 if p:IsA('MeshPart') then
  local key=p.Name:match("^FQ_%w+_%a+%d+")
  assert(key)
  local desc=data.meshes[key]
  assert(desc and not seen[key],p.Name)
  seen[key]=true
  local part=p:Clone()
  local mat=data.palette[desc[2]]
  part.Name=key
  part.Size=Vector3.new(desc[6],desc[8],desc[7])
  part.CFrame=loc(desc[3],desc[4],desc[5],math.pi)
  part.PivotOffset=CFrame.identity
  part.Anchored=true part.CanCollide=false part.CanTouch=false part.CanQuery=false
  part.Material=Enum.Material[mat[2]]
  part.Color=Color3.fromHex(mat[1])
  if mat[2]=='Neon' then part.CastShadow=false end
  if desc[1]=='Balconies' then tags:AddTag(part,'ClimbLedge') end
  part.Parent=groups[desc[1]]
  visual+=1
 end
end
assert(visual==57)
local function partFor(m:Model,name:string,cf:CFrame,size:Vector3):BasePart
 local p:BasePart=if name=="AccessLadder" then Instance.new("TrussPart") else Instance.new("Part")
 p.Name=name p.Anchored=true p.CanTouch=false p.CastShadow=false
 p.Transparency=1 p.CFrame=cf p.Size=size
 p.Parent=m
 return p
end
for _,v in data.solids do
 local p=partFor(groups[v[1]],v[2],loc(v[3],v[4],v[5],v[9],v[10]),Vector3.new(v[6],v[8],v[7]))
 if v[11]==1 then tags:AddTag(p,'ClimbLedge') end
 if v[2]=='Ledge_Bracket' then p.CanCollide=false end
 if v[2]=='Ledge_Sill' then p:SetAttribute("Projection",.92) end
end
local signs=groups.Signs
local function lettering(name:string,cf:CFrame,w:number,h:number,word:string,col:string)
 local p=partFor(signs,name,cf,Vector3.new(w,h,.04))
 p.CanCollide=false p.CanQuery=false
 local gui=Instance.new('SurfaceGui')
 gui.Name='NeonLettering'
 gui.Face=Enum.NormalId.Front
 gui.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud
 gui.PixelsPerStud=65
 gui.LightInfluence=0 gui.Brightness=2 gui.MaxDistance=180
 gui.Parent=p
 local text=Instance.new('TextLabel')
 text.Size=UDim2.fromScale(1,1) text.BackgroundTransparency=1
 text.Text=word text.TextScaled=true text.Font=Enum.Font.GothamBold
 text.TextColor3=Color3.fromHex(col)
 text.TextStrokeTransparency=.38 text.TextStrokeColor3=Color3.fromHex('db3931')
 text.Parent=gui
end
local title="LIVE JAZZ"
for i=1,#title do
 local angle=(i-.5)*math.pi/18
 if title:sub(i,i)~=' ' then
  lettering('Marquee_'..i,loc(15+10.915*math.sin(angle),-12-10.915*math.cos(angle),12.05,angle+math.pi),1.51,1.62,title:sub(i,i),'ffe4a7')
 end
end
for _,f in {-1,1} do
 for i=1,5 do
  lettering('Blade_'..i,loc(24.35,2-f*.49,21.48+(3-i)*2.65,if f==1 then math.pi else 0),2.42,2.18,string.sub("DINER",i,i),'bdeaff')
 end
end
for _,v in data.lights do
 local p=partFor(signs,'Sconce',loc(v[1],v[2],v[3]),Vector3.one*.1)
 p.CanCollide=false p.CanQuery=false
 local light=Instance.new("PointLight")
 light.Color=Color3.fromHex(data.palette[v[4]][1])
 light.Range=v[5] light.Brightness=v[6] light.Shadows=false light.Parent=p
end
local m=model
for _,p in m.Roof:GetChildren() do
 if p:IsA("BasePart") and p.Name=='Ledge_Cornice' then
  p.Size=Vector3.new(p.Size.X,p.Size.Y,1.94)
  p.CFrame=p.CFrame*CFrame.new(0,0,.31)
 elseif p:IsA("BasePart") and p.Name=='RoofDeck' and p.Size.X>5 then
  local dx=if p.Position.X < -70 then .78 else -.78
  local dz=if p.Size.Z>35 then 0 else .78
  p.Size-=Vector3.new(1.56,0,if dz==0 then 3.12 else 1.56)
  p.Position+=Vector3.new(dx,0,dz)
 end
end
for _,p in m.Facade:GetChildren() do
 if p:IsA("BasePart") and p.Name=='WallCore' then
  p.Size-=Vector3.new(0,1.5,0)
  p.Position-=Vector3.yAxis*.75
 end
end
local function trim(p:BasePart,name:string,w:number,h:number,depth:number,off:number,up:number,mat:Enum.Material,color:string)
 local q=Instance.new("Part")
 q.Name=name q.Anchored=true q.CanCollide=false q.CanTouch=false q.CanQuery=false
 q.Material=mat q.Color=Color3.fromHex(color)
 q.Size=Vector3.new(w,h,depth)
 q.CFrame=p.CFrame*CFrame.new(0,up,off+.19)
 q.Parent=m.Windows
 return q
end
for _,p in m.Windows:GetChildren() do
 if p:IsA("BasePart") and p.Name=="Ledge_Sill" and p.Position.Y<6 then
  p.Position+=Vector3.yAxis*2.8
  local w=p.Size.X
  trim(p,'StoneTransom',w,.26,.92,.46,-.05,Enum.Material.Concrete,'d9c195')
  trim(p,'TransomLip',w-.14,.10,.84,.42,.13,Enum.Material.Concrete,'e4d1ad')
  trim(p,'SashReturn',w-.36,.15,.66,.33,-.25,Enum.Material.Slate,'967d68')
  for _,d in {-1,1} do
   local q=trim(p,'Ledge_Bracket',.19,.69,.54,.27,-.61,Enum.Material.Metal,'232a2b')
   q.CFrame*=CFrame.new(d*(w*.5-.61),0,0)
   q:AddTag('ClimbLedge')
  end
 end
end
for _,p in m.Windows:GetChildren() do
 if p:IsA("BasePart") and p.Name=="Ledge_Sill" and p.Position.Y<10 then
  local face=Instance.new("Part")
  face.Name="SillApron"
  face.Anchored=true face.CanTouch=false face.Transparency=1 face.CastShadow=false
  face.Size=Vector3.new(p.Size.X,4.55,.12)
  face.CFrame=p.CFrame*CFrame.new(0,-2.095,.84)
  face.Parent=m.Windows
 end
end
assert(not m:GetAttribute("SillPitch"),"Already adjusted")
local scale=40.925/45
for _,p in m:GetDescendants() do
 if not p:IsA("BasePart") then continue end
 local n=p.Name
 local y=p.Position.Y
 local h=p.Size.Y
 local goal=y*scale
 local height=h*scale
 if p:IsDescendantOf(m.Roof) then
  goal=y-4.075 height=h
 elseif p:IsDescendantOf(m.Windows) then
  if n=="Ledge_Sill" then
   height=h
   goal=(if y<12 then 8.5 elseif y<26 then 20 else 31.5)-height/2
  elseif not p:IsA("MeshPart") and y>7 and y<9 then
   goal=y+.2 height=h
  elseif n=="SillApron" then
   goal=y+.2 height=h
  else
   goal=20+(y-21.5)*11.5/15 height=h*11.5/15
  end
 elseif n=="StairRun" then
  local v=p.CFrame.RightVector
  local slope=Vector3.new(v.X,v.Y*scale,v.Z)
  local f=p.CFrame.ZVector
  p.CFrame=CFrame.fromMatrix(p.Position,slope.Unit,f:Cross(slope.Unit),f)
  p.Size=Vector3.new(p.Size.X*slope.Magnitude,h,p.Size.Z)
  height=h
 end
 p.Size=Vector3.new(p.Size.X,height,p.Size.Z)
 p.Position+=Vector3.yAxis*(goal-y)
 if n=="Ledge_Lintel" or n=="Ledge_Bracket" or n=="Ledge_Belt" or n=="Ledge_Cornice" then
  p.CanCollide=false p.CanQuery=false
 end
 if n=="Ledge_Balcony" and p.Size.X>8 then
  local cut=p.Size.Z-1.78
  p.Size=Vector3.new(p.Size.X,height,1.78)
  p.CFrame*=CFrame.new(0,0,-cut/2)
 end
 if n=="Ledge_Sill" or n=="Ledge_Parapet" then p:AddTag("ClimbLedge") else p:RemoveTag("ClimbLedge") end
end
m:SetAttribute("SillPitch",11.5)
local decks=m.Balconies:GetChildren()
for _,p in decks do
 if p:IsA('BasePart') and p.Name=='Ledge_Balcony' and p.Size.X>7 then
  local cut=p.Size.Z-1.18
  p.Size=Vector3.new(p.Size.X,p.Size.Y,1.18)
  p.CFrame*=CFrame.new(0,0,-cut/2)
  local half=p.Size.X/2
  local depth=if half>5 and half<6 then 4 else 4.55
  local gaps={}
  for _,sill in m.Windows:GetChildren() do
   if sill:IsA('BasePart') and sill.Name=='Ledge_Sill' and math.abs(sill.Position.Y-20)<1 then
    local v=p.CFrame:PointToObjectSpace(sill.Position)
    if math.abs(v.X)<half+1.8 and math.abs(v.Z)<1.1 and p.CFrame.LookVector:Dot(sill.CFrame.LookVector)>.99 then table.insert(gaps,v.X) end
   end
  end
  table.sort(gaps)
  local function panel(lo:number,hi:number)
   if hi-lo<.08 then return end
   local slab=p:Clone()
   slab.Name='DeckInfill'
   slab.Size=Vector3.new(hi-lo,p.Size.Y,depth-1.18)
   slab.CFrame=p.CFrame*CFrame.new((lo+hi)/2,0,depth/2)
   slab.Parent=p.Parent
  end
  local lo=-half
  for _,x in gaps do panel(lo,math.min(x-1.85,half)) lo=math.max(lo,x+1.85) end
  panel(lo,half)
 end
end
model.Parent=dest
source.Parent=nil
game:GetService('ChangeHistoryService'):SetWaypoint('Install French Quarter Corner')
return {model:GetFullName(),visual,#model:GetDescendants(),tostring(model:GetExtentsSize())}
