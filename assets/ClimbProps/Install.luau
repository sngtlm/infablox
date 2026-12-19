-- Run once in Studio Edit mode after installing the WestWall variant with tagged lintels.
-- Insert asset 99204663151441, then select its root model in Workspace.
local selection=game:GetService("Selection"):Get()
assert(#selection==1 and selection[1].Parent==workspace and selection[1]:IsA("Model"))
local source=selection[1]
local m=workspace.CityBlockout.Buildings.FrenchQuarterCorner
local assets=game.ReplicatedStorage.Combat.Assets
local cs=game:GetService("CollectionService")
local v=Vector3.new
local cf=CFrame.new
local flip=CFrame.Angles(0,math.pi,0)
local spec=game:GetService("HttpService"):JSONDecode([=[
{"palette":{"Iron":["343a3a","Metal",0.81,0.62],
"Soot":["1a2326","Metal",0.52,0.79],
"Brass":["b68a57","Metal",0.8,0.43],
"Copper":["985c3b","CorrodedMetal",0.72,0.65],
"Verdigris":["497465","Metal",0.49,0.78],
"Tin":["8c9a95","Metal",0.8,0.53],
"Enamel":["c5bca4","Metal",0.38,0.61],
"Marl":["bca890","Concrete",0.02,0.89],
"Stone":["897363","Slate",0.03,0.81],
"Cold":["50d7ff","Neon",0.04,0.2]},"props":{"ClimbWallVent":{"width":2.48,"projection":0.78,"pieces":{"ClimbWallVent_Iron":["Iron",0,-0.289,-0.77,2.46,0.692,1.46,408],
"ClimbWallVent_Soot":["Soot",0,-0.19,-0.8,2.19,0.076,1.16,44],
"ClimbWallVent_Copper":["Copper",0,-0.35,-0.716182,2.48,0.86,1.432364,292],
"ClimbWallVent_Brass":["Brass",0,-0.5325,-0.785,2.363014,0.043,1.072,80],
"ClimbWallVent_Verdigris":["Verdigris",0,-0.777,-0.116,2.3,0.036,0.057,12]}},"ClimbSquareLedge":{"width":2.18,"projection":0.86,"pieces":{"ClimbSquareLedge_Stone":["Stone",0,-0.39975,-0.695,2.01,0.9265,1.12,180],
"ClimbSquareLedge_Marl":["Marl",0,-0.39,-0.4415,2.18,0.94,0.883,132],
"ClimbSquareLedge_Iron":["Iron",0,-0.356,-0.854,1.832,0.768,1.13,248],
"ClimbSquareLedge_Copper":["Copper",0,-0.4225,-1.0605,1.726,0.5764,0.48645,56],
"ClimbSquareLedge_Brass":["Brass",0,-0.2565,-1.3,1.662335,0.043,0.102,40]}},"ClimbGutter":{"width":4.32,"projection":0.85,"pieces":{"ClimbGutter_Iron":["Iron",0,-0.409622,-2.0555,4.18,0.910245,4.019,860],
"ClimbGutter_Copper":["Copper",0,-0.356474,-1.967519,4.351,0.942616,3.912037,304],
"ClimbGutter_Verdigris":["Verdigris",0,-0.409867,-1.95307,4.28,0.687734,3.333859,80],
"ClimbGutter_Tin":["Tin",0,-0.4285,-1.669,4.38,0.847,3.338,220],
"ClimbGutter_Brass":["Brass",0,-0.173,-2.0245,3.528335,0.052,2.551,140]}},"ClimbACUnit":{"width":3.48,"projection":1.32,"pieces":{"ClimbACUnit_Tin":["Tin",0,-0.679485,-1.02,3.36,1.474969,1.9,396],
"ClimbACUnit_Enamel":["Enamel",0,-0.6915,-0.93825,3.48,1.563,1.8765,136],
"ClimbACUnit_Iron":["Iron",0,-0.6985,-1.54285,3.413,1.523,2.6483,868],
"ClimbACUnit_Soot":["Soot",-0.04525,-0.687264,-1.4734,2.9325,1.417472,2.368801,144],
"ClimbACUnit_Cold":["Cold",1.18,-1.408,-0.591,0.384,0.062,0.096,12],
"ClimbACUnit_Copper":["Copper",-0.016391,-0.689813,-1.443807,3.064648,1.268373,2.677266,316],
"ClimbACUnit_Brass":["Brass",0,-0.753,-1.5115,3.246622,1.174,2.559,120]}}},"windows":{"FQ_Windows_Verde0":[0.6355,0,28.259107,41.430998,36.701999,16.223817,384],
"FQ_Windows_Trim0":[1.266499,0,22.127499,40.162999,36.695998,28.926332,1620],
"FQ_Windows_Teal0":[0.59625,0,22.093,41.582503,36.775003,28.857333,2280],
"FQ_Windows_Stone0":[0.8525,0,22.391999,42.135,37.840002,29.869335,2040],
"FQ_Windows_Rust0":[1.050001,0,19.156667,41.4,37.5,23.927668,816],
"FQ_Windows_Pane0":[0.741751,0,22.127499,40.9035,36.387001,28.581333,252],
"FQ_Windows_Oxide0":[1.340256,0,25.197925,40.149491,36.830003,24.158253,1224],
"FQ_Windows_Kiln0":[0.989145,0,25.20964,40.851709,36.830003,23.977269,816],
"FQ_Windows_Iron0":[1.089501,0,19.481158,41.369002,37.548,25.542647,5196],
"FQ_Windows_Brick0":[0.638034,0,25.197925,41.553933,36.830003,24.158253,1224],
"FQ_Windows_Black0":[0.5845,0,22.127501,41.149,36.318002,28.911001,408],
"FQ_Windows_Ash0":[0.789499,0,22.185002,41.709001,37.287998,29.792663,1788],
"FQ_Windows_Amber0":[1.26175,0,22.127499,39.863501,36.387001,28.581333,156]}}
]=])
local raw={}
for _,p in source:GetDescendants() do
    if p:IsA("MeshPart") then
        assert(not raw[p.Name] and p.TextureID=="")
        raw[p.Name]=p
    else
        assert(p:IsA("Model") or p:IsA("PackageLink"),"Unexpected import")
    end
end
local function read(name,row,i)
    local q=assert(raw[name],name)
    local size=v(row[i+3],row[i+5],row[i+4])
    local pos=v(row[i],row[i+2],-row[i+1])
    assert((q.Size/.28-size).Magnitude<.003,"Scale mismatch: "..name)
    raw[name]=nil
    return q,size,pos
end
local windows={}
for name,row in spec.windows do
    local part=m.Windows[name]
    local src,size,pos=read("Fit_"..name:sub(12),row,1)
    local frame=cf(v(-70,0,-73)+pos)*part.CFrame.Rotation
    assert(frame.X-size.X/2> -90.55)
    table.insert(windows,{part=part,backup=part:Clone(),mesh=src,size=size,cf=frame})
end
assert(not assets:FindFirstChild("ClimbProps") and not m:FindFirstChild("ClimbRoutes"))
assert(#windows==13 and m.LightningRidePole:GetAttribute("Wall")=="West")
local templates=Instance.new("Folder")
templates.Name="ClimbProps"
local function volume(name,size,pos,solid)
    local p=Instance.new("Part")
    p.Name=name
    p.Size=size
    p.CFrame=cf(pos)
    p.Anchored=true
    p.Transparency=1
    p.CastShadow=false
    p.CanCollide=solid
    p.CanQuery=true
    p.CanTouch=false
    return p
end
-- All pivots are the wall contact at the grab height. Local +Z faces out.
for name,rec in spec.props do
    local model=Instance.new("Model")
    model.Name=name
    local ac=name=="ClimbACUnit"
    local grab=volume("Grab",v(rec.width,.24,rec.projection+.25),v(0,-.12,(rec.projection-.25)/2),false)
    grab:SetAttribute("Projection",rec.projection)
    grab:AddTag("ClimbLedge")
    grab.Parent=model
    local primary=grab
    if ac then
        model:AddTag("DrainableAC")
        primary=volume("Housing",v(3.36,1.9,1.236),v(0,-1.02,.56),true)
        primary:AddTag("PowerSource")
        primary.Parent=model
    end
    for key,row in rec.pieces do
        local q,size,pos=read(key,row,2)
        local p=q:Clone()
        local palette=spec.palette[row[1]]
        p.Name=row[1]
        p.Color=Color3.fromHex(palette[1])
        p.Material=Enum.Material[palette[2]]
        p.Size=size
        p.CFrame=cf(pos)*flip
        p.PivotOffset=CFrame.identity
        p.Anchored=true
        p.CanCollide=false
        p.CanTouch=false
        p.CanQuery=false
        p.Parent=model
        if row[1]=="Cold" then
            p.Name="GlowStrip"
            p.CastShadow=false
            p.Parent=primary
            local light=Instance.new("PointLight")
            light.Color=p.Color
            light.Range=2.65
            light.Brightness=.38
            light.Parent=p
        end
    end
    primary.PivotOffset=primary.CFrame:Inverse()
    model.PrimaryPart=primary
    model.Parent=templates
end
assert(#templates:GetChildren()==4 and next(raw)==nil)

local routes=Instance.new("Folder")
routes.Name="ClimbRoutes"
local remove,raise={},{}
local function route(label,base,layout)
    local group=Instance.new("Model")
    group.Name=label
    group.Parent=routes
    local n=0
    for _,p in m.Windows:GetChildren() do
        if not p:IsA("BasePart") or p:IsA("MeshPart") then continue end
        local rel=base:PointToObjectSpace(p.Position)
        if math.abs(rel.X)<3.4 and math.abs(rel.Z)<1 and rel.Y>16 then
            assert(p.Name=="Ledge_Sill" or p.Name=="Ledge_Lintel" or p.Name=="Ledge_Bracket")
            table.insert(remove,p)
            n+=1
        end
    end
    assert(n==10,label.." bay changed")
    for i,slot in layout do
        local model=templates["Climb"..slot[1]]:Clone()
        model:PivotTo(base*cf(slot[2],20+(i-1)*5.75,0))
        model.Parent=group
    end
end
route("Front",cf(-80,0,-55),{
    {"WallVent",-.68},{"ACUnit",.56},{"SquareLedge",-.74},{"Gutter",.34}
})
route("East",cf(-49,0,-72)*CFrame.Angles(0,math.pi/2,0),{
    {"SquareLedge",-.66},{"WallVent",.48},{"ACUnit",-.61},{"Gutter",.28}
})
route("Rear",cf(-70,0,-91)*flip,{
    {"SquareLedge",-.78},{"ACUnit",.58},{"WallVent",.58},{"Gutter",-.36}
})
-- Close the original 5.98 gap without moving the visible storefront arch.
for _,p in m.Windows:GetChildren() do
    if p.Name=="Ledge_Lintel" and p.Position.Y<16 then
        assert(p:HasTag("ClimbLedge") and p.Transparency==1 and not p.CanCollide)
        raise[p]=p.CFrame
    end
end
local function install()
    for _,r in windows do
        r.part:ApplyMesh(r.mesh)
        r.part.Size=r.size
        r.part.CFrame=r.cf
        assert(r.part.MeshId==r.mesh.MeshId and r.part.Color==r.backup.Color and r.part.Material==r.backup.Material)
    end
    for _,p in remove do p.Parent=nil end
    for p in raise do p.Position+=v(0,14.16-p.Size.Y/2-p.Position.Y,0) end
    templates.Parent=assets
    routes.Parent=m
    local holds,drains,power=0,0,0
    for _,p in m:GetDescendants() do
        if p:HasTag("ClimbLedge") then holds+=1 end
        if p:IsDescendantOf(routes) then
            if p:IsA("BasePart") then assert(p.Anchored) end
            if p:HasTag("ClimbLedge") then
                assert(not p.CanCollide and p.CanQuery and p.Name=="Grab")
            end
            if p:HasTag("DrainableAC") then
                assert(p.PrimaryPart==p.Housing and p.Housing.GlowStrip.Material==Enum.Material.Neon)
                drains+=1
            end
            if p:HasTag("PowerSource") then assert(p.CanCollide and p.Name=="Housing") power+=1 end
        end
    end
    assert(holds==92 and drains==3 and power==3,"Unexpected tag counts")
    return {holds=holds,ACs=drains,templates=#templates:GetChildren(),removed=#remove}
end
local ok,result=pcall(install)
if not ok then
    templates:Destroy()
    routes:Destroy()
    for _,p in remove do p.Parent=m.Windows end
    for p,old in raise do p.CFrame=old end
    for _,r in windows do
        r.part:ApplyMesh(r.backup)
        r.part.Size=r.backup.Size
        r.part.CFrame=r.backup.CFrame
    end
    error(result)
end
for _,p in remove do
    p:RemoveTag("ClimbLedge")
    p:Destroy()
end
for _,r in windows do r.backup:Destroy() end
source:Destroy()
game:GetService("ChangeHistoryService"):SetWaypoint("Canal Works climb props and three routes")
return result
