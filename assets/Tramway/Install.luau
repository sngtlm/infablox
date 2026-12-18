-- Studio edit mode. Imports the local Blender profiles without publishing mesh assets.
local grid = workspace.CityBlockout.PowerGrid
local fq = workspace.CityBlockout.Buildings.FrenchQuarterCorner
local old = grid.Tramway

local oldParts = {}
for _, p in old:GetDescendants() do
    if p:IsA("BasePart") then table.insert(oldParts,p) else assert(p:IsA("Folder")) end
end
assert(#oldParts==911 and #old.ContactWires:GetChildren()==4,"Unexpected old layout")
local cs = game:GetService("CollectionService")
local protected = {}
local function remember(p)
    protected[p] = p.Parent
end
local clips = game.ReplicatedStorage.Combat.Animations.RailSlide
assert(#clips:GetChildren()==5)
for _,p in clips:GetDescendants() do remember(p) end
local ledges = cs:GetTagged("ClimbLedge")
assert(#ledges==64)
for _,p in ledges do assert(p:IsDescendantOf(fq)) remember(p) end
for _,p in fq.LightningRidePole:GetDescendants() do remember(p) end
local launch = fq.LightningRidePole.Line.Shaft.LaunchPoint.WorldPosition
local model = Instance.new("Model")
model.Name = "CanalLine"
local function folder(name)
    local f = Instance.new("Folder")
    f.Name = name
    f.Parent = model
    return f
end
local posts, spans, rails = folder("Standards"), folder("Spans"), folder("ContactWires")
local v = Vector3.new
local function steel(parent,name,cf,size)
    local p = Instance.new("Part")
    p.Name = name
    p.Color = Color3.fromRGB(64,60,55)
    p.Material = Enum.Material.Metal
    p.Size = size
    p.CFrame = cf
    p.Anchored = true
    p.CanCollide = parent==rails
    p.CanQuery = p.CanCollide
    p.CanTouch = p.CanCollide
    p.CastShadow = false
    p.Parent = parent
    return p
end
-- Post foot at the origin. Lamp faces +X before placement.
-- Stud-space lathe paths from Blender build.py. Batch matching metals once for local reuse.
local profiles = {
    {{0,0,0.41},{0,0.14,0.41},{0,0.21,0.34},{0,1.1,0.3},{0,1.28,0.23},{0,1.4,0.174},{0,14.93,0.146},{0,15,0.22},{0,15.09,0.22}},
    {{0,14.07,0.18},{0,14.13,0.23},{0,14.59,0.23},{0,14.66,0.18}},
    {{0,11.08,0.093},{0.76,11.08,0.09},{0.96,11.15,0.095},{1.05,11.3,0.09},{1.05,11.62,0.085}},
    {{1.05,11.47,0.13},{1.05,11.55,0.19},{1.05,11.62,0.13},{1.05,11.75,0.28},{1.05,11.82,0.3}},
    {{1.05,12.64,0.46},{1.05,12.73,0.46},{1.05,12.86,0.29},{1.05,12.89,0.12},{1.05,13,0.1}},
    {{0.8,11.8,0.029},{0.5800000000000001,12.23,0.029},{0.5700000000000001,12.5,0.029},{0.6300000000000001,12.67,0.029}},
    {{1.3,11.8,0.029},{1.52,12.23,0.029},{1.53,12.5,0.029},{1.47,12.67,0.029}},
    {{0,14.35,0.085},{0.38,14.35,0.085}},
    {{0,15.08,0.23},{0,15.15,0.19},{0,15.19,0.08}},
    {{0,1.294,0.22},{0,1.3860000000000001,0.22}},
    {{0,7.654,0.19},{0,7.746,0.19}},
    {{0,11.014000000000001,0.21},{0,11.106,0.21}},
    {{0,14.764000000000001,0.174},{0,14.856,0.174}},
    {{1.05,12.69,0.47},{1.05,12.73,0.47}},
    {{0.26,14.35,0.14},{0.324,14.35,0.14}},
    {{0.36,14.35,0.14},{0.424,14.35,0.14}},
    {{1.05,11.8,0.25},{1.05,12.23,0.462},{1.05,12.48,0.47},{1.05,12.66,0.42}},
}
local source = Instance.new("Folder")
for index,profile in profiles do
    if index==17 then break end
    local group = if index<=8 then "Foundry" else "Oxide"
    local f = source:FindFirstChild(group) or Instance.new("Folder")
    f.Name=group
    f.Parent=source
    for i=2,#profile do
        local a,b=profile[i-1],profile[i]
        local u,w=v(a[1],a[2],0),v(b[1],b[2],0)
        local axis=(w-u).Unit
        local diameter=a[3]+b[3]
        local cf=CFrame.fromMatrix((u+w)/2,axis,Vector3.zAxis)
        local p=steel(f,group,cf,v((w-u).Magnitude+.012,diameter,diameter))
        p.Shape=Enum.PartType.Cylinder
    end
end
local template=Instance.new("Folder")
for _,f in source:GetChildren() do
    local parts=f:GetChildren()
    local first=table.remove(parts,1)
    local result=game:GetService("GeometryService"):UnionAsync(first,parts,{SplitApart=false,CollisionFidelity=Enum.CollisionFidelity.Box})
    assert(#result==1)
    local p=result[1]
    p.Name=f.Name
    p.UsePartColor=true
    p.Color=if f.Name=="Oxide" then Color3.fromRGB(162,138,92) else Color3.fromRGB(52,56,56)
    p.Parent=template
end
local bulb=profiles[17]
local bottom,top=bulb[1][2],bulb[4][2]
local glass=steel(template,"Opaline",CFrame.new(bulb[1][1],(bottom+top)/2,0),v(.917,top-bottom,.917))
glass.Shape=Enum.PartType.Ball
glass.Material=Enum.Material.SmoothPlastic
glass.Color=Color3.fromRGB(219,199,163)
local function place(base)
    for _,part in template:GetChildren() do
        local p=part:Clone()
        p.CFrame=base*part.CFrame
        p.Anchored=true
        p.CanCollide=false
        p.CanQuery=false
        p.CanTouch=false
        p.CastShadow=true
        p.Parent=posts
    end
end
local stations = {-105,-78,-44,-10,24,51,93}
local center = -46.15
local pitch = 2.5
local h = 14.35
for i,x in stations do
    steel(spans,"CrossSpan",CFrame.new(x,h,center),v(.073,.073,10.48))
    for _,d in {-1,1} do
        local foot = v(x,0,center-d*5.55)
        local ground = workspace:Raycast(foot+v(0,16,0),v(0,-17,0))
        assert(ground and math.abs(ground.Position.Y)<.01,"Obstructed footing "..tostring(foot))
        local base = CFrame.new(foot)*CFrame.Angles(0,-d*math.pi/2,0)
        place(base)
        steel(spans,"Saddle",CFrame.new(x,h,center+d*pitch/2),v(.64,.16,.34))
    end
end
-- Keep local Z along the entire run so projection never snaps at a support.
for _,d in {-1,1} do
    local z = center+d*pitch/2
    local a,b = v(stations[1],h,z),v(stations[#stations],h,z)
    local p = steel(rails,if d<0 then "Uptown" else "Downtown",CFrame.lookAt((a+b)/2,b),v(.145,.145,(b-a).Magnitude))
    p.Color = Color3.fromRGB(89,86,81)
    cs:AddTag(p,"GrindRail")
end
local count = 0
for _,p in model:GetDescendants() do
    if not p:IsA("BasePart") then continue end
    count += 1
    assert(p.Anchored and p:HasTag("GrindRail")== (p.Parent==rails))
    local cf,half=p.ExtentsCFrame,p.ExtentsSize/2
    local top=cf.Y+math.abs(cf.XVector.Y)*half.X+math.abs(cf.YVector.Y)*half.Y+math.abs(cf.ZVector.Y)*half.Z
    assert(top<launch.Y-25)
end
assert(count==65)
old:Destroy()
source:Destroy()
model.Parent = grid
for _,p in oldParts do assert(p.Parent==nil) end
for p,parent in protected do assert(p.Parent==parent) end
for _,p in ledges do assert(p:HasTag("ClimbLedge")) end
assert(fq.LightningRidePole.Line.Shaft:HasTag("LightningRidePole"))
game:GetService("ChangeHistoryService"):SetWaypoint("Replace 911-part grid with Canal Line")
return {removed=#oldParts,installed=count,protected=#clips:GetChildren(),rails=#cs:GetTagged("GrindRail")}
