-- Edit mode audit. No writes or playtest required.
local city=workspace.CityBlockout
local m=city.Buildings.FrenchQuarterCorner
local kit=game.ReplicatedStorage.Combat.Assets.ClimbProps
local counts={}
local heights={}
local all,ac,power,plates,tram,poles=0,0,0,0,0,0
local function checkModel(model)
    assert(model.Grab:HasTag("ClimbLedge") and not model.Grab.CanCollide and model.Grab.CanQuery)
    local pivot=model:GetPivot()
    assert(math.abs(model.Grab.Position.Y+model.Grab.Size.Y/2-pivot.Y)<.001)
    local minimum=math.huge
    for _,p in model:GetDescendants() do
        if not p:IsA("BasePart") then continue end
        assert(p.Anchored)
        assert(p.CanCollide==(p.Name=="Housing") and p:HasTag("ClimbLedge")==(p.Name=="Grab"))
        if p:IsA("MeshPart") then
            local center=pivot:PointToObjectSpace(p.Position)
            minimum=math.min(minimum,center.Z-p.Size.Z/2)
        end
    end
    assert(minimum<=0 and minimum>-.2)
    if model.Name=="ClimbACUnit" then
        local housing=model.Housing
        assert(model:HasTag("DrainableAC") and model.PrimaryPart==housing)
        assert(housing:HasTag("PowerSource") and not housing:HasTag("ElectricTarget"))
        assert(housing.GlowStrip.Material==Enum.Material.Neon)
        assert(housing.GlowStrip:FindFirstChildOfClass("PointLight"))
        assert(housing.CanCollide and housing.CanQuery)
    end
end
for _,model in kit:GetChildren() do checkModel(model) end
assert(#kit:GetChildren()==4)
for _,p in city.PowerGrid.CanalLine:GetDescendants() do
    if p:IsA("BasePart") then tram+=1 end
end
for _,p in m:GetDescendants() do
    if p:HasTag("ClimbLedge") then
        local name=if p.Name=="Grab" then p.Parent.Name else p.Name
        counts[name]=(counts[name] or 0)+1
        all+=1
        assert(p.Anchored and p.CanQuery)
        local y=math.round((p.Position.Y+p.Size.Y/2)*1000)/1000
        if name=="Ledge_Parapet" then assert(y==43) else assert(p.Position.X> -90) end
        heights[y]=true
    end
    if p:HasTag("DrainableAC") then ac+=1 end
    if p:HasTag("PowerSource") then power+=1 end
    if p:HasTag("LightningRidePole") then
        poles+=1
        assert((p.LaunchPoint.WorldPosition-Vector3.new(-92.34,44.12,-73)).Magnitude<.002)
    end
end
local expected={Ledge_Sill=34,Ledge_Lintel=34,Ledge_Parapet=12,ClimbWallVent=3,
    ClimbSquareLedge=3,ClimbGutter=3,ClimbACUnit=3}
for name,n in expected do assert(counts[name]==n,name) end
local ray=RaycastParams.new()
ray.FilterType=Enum.RaycastFilterType.Include
ray.FilterDescendantsInstances={m.Facade}
ray.RespectCanCollide=true
for _,route in m.ClimbRoutes:GetChildren() do
    local tops={8.5,14.16,43}
    for _,model in route:GetChildren() do
        checkModel(model)
        local pivot=model:GetPivot()
        local n=pivot.ZVector
        local hit=workspace:Raycast(pivot.Position+n*2,-n*2.1,ray)
        assert(hit and hit.Instance.Name=="Masonry" and math.abs(hit.Distance-2)<.002)
        plates+=1
        table.insert(tops,pivot.Y)
    end
    table.sort(tops)
    assert(#tops==7)
    for i=2,#tops do
        local gap=tops[i]-tops[i-1]
        assert(gap>=5 and gap<=5.9)
    end
end
assert(all==92 and ac==3 and power==3 and poles==1 and plates==12 and tram==65)
local levels={}
for y in heights do table.insert(levels,y) end
table.sort(levels)
return {templates=#kit:GetChildren(),counts=counts,total=all,ACs=ac,power=power,flush=plates,tiers=levels,tram=tram,west=poles}
