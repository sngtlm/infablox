--!strict
-- Run once in Studio edit mode, in the original CityBlockout.
local city=workspace.CityBlockout
local grid=city.PowerGrid
local fq=city.Buildings.FrenchQuarterCorner
local cs=game:GetService("CollectionService")
local ledges=cs:GetTagged("ClimbLedge")
local shaft=fq.LightningRidePole.Line.Shaft
assert(#ledges==64 and shaft:HasTag("LightningRidePole"))
local old=grid:GetChildren()
assert(#old==32 and not grid:FindFirstChild("Tramway"),"Review changed PowerGrid before replacing")
for _,p in old do
    assert(p:IsA("BasePart") and #p:GetChildren()==0 and
        (p.Name:match("^UtilityPole_") or p.Name:match("^FQC_Pole_") or
        p.Name:match("^RoofMast_") or p.Name:match("^FQC_RoofMast_") or
        p.Name:match("^GrindCable_") or p.Name:match("^FQC_GrindCable_")),p.Name)
end
local model=Instance.new("Model")
model.Name="Tramway"
local function group(name:string)
    local f=Instance.new("Folder")
    f.Name=name f.Parent=model
    return f
end
local mounts=group("WallRosettes")
local standards=group("SpanStandards")
local overhead=group("Suspension")
local track=group("ContactWires")
local v=Vector3.new
local up=Vector3.yAxis
local x,z=Vector3.xAxis,Vector3.zAxis
local iron=Color3.fromRGB(48,57,55)
local bronze=Color3.fromRGB(140,96,56)
local wire=Color3.fromRGB(39,38,36)
local porcelain=Color3.fromRGB(197,188,154)
local function part(f:Folder,n:string,cf:CFrame,size:Vector3,c:Color3)
    local p=Instance.new("Part")
    p.Name=n p.Size=size p.CFrame=cf p.Color=c p.Anchored=true
    p.Material=if c==porcelain then Enum.Material.SmoothPlastic elseif c==bronze then Enum.Material.CorrodedMetal else Enum.Material.Metal
    p.CanCollide=f==track
    p.CanTouch=p.CanCollide p.CanQuery=p.CanCollide
    p.CastShadow=f==mounts or f==standards
    p.Parent=f
    return p
end
local function line(f:Folder,n:string,a:Vector3,b:Vector3,d:number,c:Color3)
    return part(f,n,CFrame.lookAt((a+b)/2,b,if math.abs((b-a).Unit.Y)>.99 then x else up),v(d,d,(b-a).Magnitude),c)
end
local function disc(f:Folder,n:string,pos:Vector3,axis:Vector3,w:number,d:number,c:Color3)
    local second=if math.abs(axis.Y)>.98 then x else up
    local p=part(f,n,CFrame.fromMatrix(pos,axis,second),v(w,d,d),c)
    p.Shape=Enum.PartType.Cylinder
end
local function anchor(a:Vector3,dir:Vector3,target:Vector3)
    local side=dir:Cross(up)
    disc(mounts,"CastRosette",a+dir*.07,dir,.24,1.54,iron)
    disc(mounts,"Patina",a+dir*.2,dir,.08,1.14,bronze)
    disc(mounts,"Boss",a+dir*.29,dir,.16,.88,iron)
    for i=0,5 do
        local t=i*math.pi/3
        disc(mounts,"Stud",a+dir*.2+(side*math.cos(t)+up*math.sin(t))*.64,dir,.11,.14,bronze)
    end
    local center=a+dir*.69
    line(mounts,"Shank",a+dir*.3,center-dir*.21,.18,iron)
    local function rim(i:number)
        return center+.27*(dir*math.cos(i*math.pi/4)+up*math.sin(i*math.pi/4))
    end
    for i=0,7 do line(mounts,"ForgedEye",rim(i),rim(i+1),.105,iron) end
    for _,k in {-1,1} do line(mounts,"Brace",a+up*.54*k+dir*.18,center-dir*.22,.09,iron) end
    disc(mounts,"StrainCore",a+dir*1.51,dir,1.19,.19,bronze)
    for i=0,3 do disc(mounts,"PorcelainSkirt",a+dir*(1.21+i*.19),dir,.13,.48,porcelain) end
    line(overhead,"Span",a+dir*2.06,target,.078,iron)
end
local function standard(pos:Vector3,target:Vector3)
    disc(standards,"Pedestal",pos+up*1.5,up,3,1,iron)
    disc(standards,"Shaft",pos+up*19,up,34,.44,iron)
    for _,h in {.22,2.8,3.1,34.7,35.5,36} do
        disc(standards,"Ferrule",pos+up*h,up,.19,if h<3 then 1.21 else .68,bronze)
    end
    local head=pos+up*35.5
    line(standards,"Stay",head,target,.09,iron)
    line(standards,"Knee",head-up*3,head:Lerp(target,.35),.115,iron)
end
-- One uninterrupted local-Z travel surface per street. Messenger sags between saddles.
local function route(name:string,origin:Vector3,dir:Vector3,stops:{number})
    local function at(t:number) return origin+dir*t end
    local rail=line(track,name,at(stops[1]),at(stops[#stops]),.28,wire)
    rail:AddTag("GrindRail")
    local function drop(p:Vector3,q:Vector3)
        line(overhead,"Dropper",p,q,.052,iron)
        disc(overhead,"ContactClamp",p,dir,.36,.35,bronze)
    end
    for i,t in stops do
        local a=at(t)
        drop(a,a+up*6)
        if i==1 then continue end
        local prev=at(stops[i-1])+up*6
        local count=math.max(4,math.ceil((t-stops[i-1])/4))
        for j=1,count do
            local u=j/count
            local foot=at(stops[i-1]*(1-u)+t*u)
            local point=foot+up*(6-3.2*u*(1-u))
            line(overhead,"Messenger",prev,point,.085,iron)
            if j<count and j%2==0 then drop(foot,point) end
            prev=point
        end
    end
end
route("GrindCable_NorthStreet",v(0,31,-46),x,{-88,-78,-59,-36,-18,17,46})
route("GrindCable_WestStreet",v(-36,31,0),z,{-87,-77,-65,-46,-30,-1,46})
route("GrindCable_EastStreet",v(46,31,0),z,{-46,-32,-2,46})
route("GrindCable_SouthStreet",v(0,31,46),x,{-36,0,46})
for _,i in {-88,-78,-59,-18,17} do
    local q=v(i,37,-46)
    anchor(v(i,38.8,-55),z,q)
    if i< -50 then anchor(v(i,35,-36),-z,q) else standard(v(i,0,-37),q) end
end
for _,i in {-87,-77,-65} do
    local q=v(-36,37,i)
    anchor(v(-49,38.8,i),x,q)
    anchor(v(-22,38.8,i),-x,q)
end
for _,i in {-30,-1} do
    local q=v(-36,37,i)
    anchor(v(-54,35,i),x,q)
    standard(v(-27,0,i),q)
end
for _,i in {-32,-2} do
    local q=v(46,37,i)
    anchor(v(55,38,i),-x,q)
    standard(v(37,0,i),q)
end
-- Junction stays and southern open street.
anchor(v(-49,38.8,-63),x,v(-36,37,-46))
anchor(v(57,39,-39),-z,v(46,37,-46))
anchor(v(51,38,48),-x,v(46,37,46))
standard(v(-30,0,-37),v(-36,37,-46))
standard(v(37,0,-37),v(46,37,-46))
for _,i in {-36,0,46} do standard(v(math.clamp(i,-35,37),0,37),v(i,37,46)) end
for _,p in old do p.Parent=nil end
model.Parent=grid
for _,p in ledges do assert(p:HasTag("ClimbLedge") and p:IsDescendantOf(fq)) end
assert(shaft==fq.LightningRidePole.Line.Shaft and shaft:HasTag("LightningRidePole"))
game:GetService("ChangeHistoryService"):SetWaypoint("Replace utility grid with streetcar overhead")
return #model:GetDescendants()
