-- Studio Edit mode migration for FrenchQuarterCorner with one front-mounted pole.
-- Only the Windows batches cross elevations. The underlying brick and render are continuous.
-- Select the freshly inserted model from Roblox asset 120071178322868.
local selected=game:GetService("Selection"):Get()
assert(#selected==1 and selected[1].Parent==workspace and selected[1]:IsA("Model"))
local source=selected[1]
for _,item in source:GetDescendants() do
    assert(item:IsA("PackageLink") or (item:IsA("Model") and item.Name:match("^Retained_"))
        or (item:IsA("MeshPart") and item.Name:match("^FQ_Windows_")), "Unexpected window import")
end
local m=workspace.CityBlockout.Buildings.FrenchQuarterCorner
local pole=m.LightningRidePole
local shaft=pole.Line.Shaft
local oldPivot=pole:GetPivot()
local wall=pole:GetAttribute("Wall")
local target=CFrame.new(-91,0,-73)*CFrame.Angles(0,math.pi/2,0)
assert(wall=="Front" and shaft:HasTag("LightningRidePole"))
assert((oldPivot.Position-Vector3.new(-83.5,0,-55)).Magnitude<.01)
local function countTagged(root,tag)
    local n=0
    for _,p in root:GetDescendants() do if p:HasTag(tag) then n+=1 end end
    return n
end
local initial=countTagged(m,"ClimbLedge")
assert(countTagged(m,"LightningRidePole")==1 and (initial==116 or initial==64))
local glow=countTagged(pole,"PoleKarmaGlow")
assert(glow==3)
local protected,remove,replacements={},{},{}
local counts={}
local function remember(p)
    protected[p]={p.Parent,p.CFrame,p.Size,p.CanCollide,p.CanQuery,p:HasTag("ClimbLedge")}
end
-- Model 120071178322868 was exported from the tier-adjusted Blender scene.
-- Dimensions are center XYZ, size XYZ in Blender studs, then triangle count.
local dims={
    FQ_Windows_Verde0={0.6355,0,28.259107,41.430998,36.701999,16.223817,432},
    FQ_Windows_Trim0={1.266499,0,22.127499,40.162999,36.695998,28.926332,1980},
    FQ_Windows_Teal0={0.59625,0,22.093,41.582503,36.775003,28.857333,2544},
    FQ_Windows_Stone0={0.8525,0,22.391999,42.135,37.840002,29.869335,2400},
    FQ_Windows_Rust0={1.050001,0,19.156667,41.4,37.5,23.927668,960},
    FQ_Windows_Pane0={0.741751,0,22.127499,40.9035,36.387001,28.581333,288},
    FQ_Windows_Oxide0={1.340256,0,25.197925,40.149491,36.830003,24.158253,1440},
    FQ_Windows_Kiln0={0.989145,0,25.20964,40.851709,36.830003,23.977269,960},
    FQ_Windows_Iron0={1.089501,0,19.481158,41.369002,37.548,25.542647,6276},
    FQ_Windows_Brick0={0.638034,0,25.197925,41.553933,36.830003,24.158253,1440},
    FQ_Windows_Black0={0.5845,0,22.127501,41.149,36.318002,28.911001,480},
    FQ_Windows_Ash0={0.789499,0,22.185002,41.709001,37.287998,29.792663,2148},
    FQ_Windows_Amber0={1.26175,0,22.127499,39.863501,36.387001,28.581333,192},
}
local function prepare(p)
    local src=source:FindFirstChild(p.Name:gsub("FQ_Windows_","Retained_"),true)
    local q=src:FindFirstChildWhichIsA("MeshPart")
    local d=dims[p.Name]
    local size=Vector3.new(d[4],d[6],d[5])
    local cf=CFrame.new(-70+d[1],d[3],-73-d[2])*p.CFrame.Rotation
    assert((q.Size/.28-size).Magnitude<.001 and q.TextureID=="",p.Name)
    assert(cf.X-size.X/2 > -90.55)
    table.insert(replacements,{part=p,mesh=q,size=size,cf=cf,backup=p:Clone()})
end
for _,p in m:GetDescendants() do
    if not p:IsA("BasePart") or p:IsDescendantOf(pole) then continue end
    if p.Parent==m.Windows and p:IsA("MeshPart") and p.Position.X-p.Size.X/2 < -90.55 then
        assert(not p.CanCollide and not p:HasTag("ClimbLedge") and #p:GetChildren()==0)
        prepare(p)
    elseif p.Parent==m.Windows and not p:IsA("MeshPart") and p.CFrame.LookVector.X>.999 then
        assert(p.Position.X < -90)
        counts[p.Name]=(counts[p.Name] or 0)+1
        assert(p:HasTag("ClimbLedge")== (p.Name=="Ledge_Sill" or (initial==116 and p.Name=="Ledge_Lintel")))
        table.insert(remove,p)
    else
        remember(p)
    end
end
assert(#remove==84 and #replacements==13)
for name,total in {Ledge_Sill=12,Ledge_Lintel=12,Ledge_Bracket=44,SillApron=4,StoneTransom=4,TransomLip=4,SashReturn=4} do
    assert(counts[name]==total,name)
end

local function validate()
    local mounted,plates,sills,parapets,lintels=0,0,0,0,0
    for p,old in protected do
        assert(p.Parent==old[1] and p.CFrame==old[2] and p.Size==old[3],p.Name)
        assert(p.CanCollide==old[4] and p.CanQuery==old[5] and p:HasTag("ClimbLedge")==old[6],p.Name)
    end
    for _,p in m:GetDescendants() do
        if p.Name=="LightningRidePole" and p:IsA("Model") then mounted+=1 end
        if p:HasTag("ClimbLedge") then
            if p.Name=="Ledge_Sill" then
                sills+=1
                assert(p.Position.X > -90)
            elseif p.Name=="Ledge_Lintel" then
                lintels+=1
                assert(p.Position.X > -90)
            else
                assert(p.Name=="Ledge_Parapet" and math.abs(p.Position.Y+p.Size.Y/2-43)<.001)
                parapets+=1
            end
        end
        if p:IsA("BasePart") and p.Parent==m.Windows then
            if p:IsA("MeshPart") then
                assert(p.ExtentsCFrame.X-p.ExtentsSize.X/2 > -90.55,p.Name)
            else
                assert(p.CFrame.LookVector.X < .999 and p.Position.X > -90,p.Name)
            end
        end
        if p:IsA("BasePart") and p:IsDescendantOf(pole) then
            assert(p.Anchored)
            if p.Name=="WallPlate" then
                plates+=1
                assert(p.Position.X-p.Size.Z/2 < -91 and p.Position.X+p.Size.Z/2 > -91)
            end
        end
    end
    assert(mounted==1 and countTagged(m,"LightningRidePole")==1 and countTagged(pole,"PoleKarmaGlow")==glow)
    assert(sills==40 and parapets==12 and plates==7)
    assert(lintels==(if initial==116 then 40 else 0))
    for name,h in {PoleBottom=3.5,PoleTop=42.88,LaunchPoint=44.12} do
        assert((shaft[name].WorldPosition-Vector3.new(-92.34,h,-73)).Magnitude<.001,name)
    end
    local launch=shaft.LaunchPoint.WorldCFrame.LookVector
    assert(launch.Y>.96 and launch.X<-.2)
    return {lintels=lintels,mountedPoles=mounted,plates=plates,sills=sills,parapets=parapets,glows=glow}
end
-- Stage the complete replacement before detaching any old parts. Restore on failure.
local ok,result=pcall(function()
    for _,p in remove do p.Parent=nil end
    for _,r in replacements do
        local p=r.part
        p:ApplyMesh(r.mesh)
        p.Size=r.size
        p.CFrame=r.cf
        assert(p.MeshId==r.mesh.MeshId and p.Material==r.backup.Material and p.Color==r.backup.Color)
        assert(p.Anchored and not p.CanCollide and not p.CanQuery)
    end
    pole:PivotTo(target)
    pole:SetAttribute("Wall","West")
    return validate()
end)
if not ok then
    for _,r in replacements do
        r.part:ApplyMesh(r.backup)
        r.part.Size=r.backup.Size
        r.part.CFrame=r.backup.CFrame
    end
    for _,p in remove do p.Parent=m.Windows end
    pole:PivotTo(oldPivot)
    pole:SetAttribute("Wall",wall)
    error(result)
end
for _,p in remove do
    p:RemoveTag("ClimbLedge")
    p:Destroy()
end
for _,r in replacements do r.backup:Destroy() end
source:Destroy()
game:GetService("ChangeHistoryService"):SetWaypoint("French Quarter west ride wall")
return result
