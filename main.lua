-- RSWA Cold War | Enemy ESP con silueta y contorno claro
-- Revision 2026-11-13. No probado dentro del juego.
-- Solo bandos opuestos identificables; no contiene evasion de anticheat.
-- Usa interfaces y Highlight nativos, sin Drawing ni librerias externas.

local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local Workspace=game:GetService("Workspace")
local me=Players.LocalPlayer
if not me then warn("RSWA: ejecutar en un contexto de cliente");return end
local playerGui=me:WaitForChild("PlayerGui",10)
if not playerGui then warn("RSWA: PlayerGui no disponible");return end
local V2,V3,RGB=Vector2.new,Vector3.new,Color3.fromRGB
local clamp=math.clamp
local CFG={
    Enabled=true,Silhouettes=true,ThroughWalls=true,FillTransparency=30,
    Names=true,Health=true,Distance=true,HealthBar=true,HeadDot=false,
    Boxes=false,Corners=true,ActualHP=false,DistanceFade=true,
    MaxDistance=1500,UpdateRate=30,MaxEntities=40,MaxHighlights=24,
}
local THEME={Enemy=RGB(185,53,43),Outline=RGB(255,247,232),Text=RGB(237,242,249),
    Accent=RGB(62,210,187),Dark=RGB(13,17,24),Surface=RGB(21,27,37)}
local running=true
local connections,cache={},{}
local function listen(signal,fn)
    local connection=signal:Connect(fn);connections[#connections+1]=connection;return connection
end
local function make(class,properties,parent)
    local object=Instance.new(class)
    for key,value in pairs(properties) do object[key]=value end
    object.Parent=parent;return object
end
local function round(object,radius) make("UICorner",{CornerRadius=UDim.new(0,radius or 6)},object) end
local function isEnemy(player)
    if not player or player==me then return false end
    if me.Team and player.Team then
        if me.Neutral or player.Neutral then return false end
        return me.Team~=player.Team
    end
    if me.Team or player.Team then return false end
    for _,key in ipairs({"Faction","TeamName","Side","Alliance"}) do
        local a,b=me:GetAttribute(key),player:GetAttribute(key)
        local ta,tb=type(a),type(b)
        if (ta=="string" or ta=="number") and (tb=="string" or tb=="number") then
            a=tostring(a):match("^%s*(.-)%s*$"):lower()
            b=tostring(b):match("^%s*(.-)%s*$"):lower()
            if a=="" or b=="" then return false end
            return a~=b
        end
    end
    if me.Neutral or player.Neutral then return false end
    return me.TeamColor~=player.TeamColor
end
local function getRoot(model)
    if not model then return nil end
    for _,name in ipairs({"HumanoidRootPart","Torso","UpperTorso","Head"}) do
        local part=model:FindFirstChild(name)
        if part and part:IsA("BasePart") then return part end
    end
    return model:IsA("Model") and model.PrimaryPart or nil
end
local function getHead(model)
    local part=model and model:FindFirstChild("Head")
    return part and part:IsA("BasePart") and part or nil
end

-- La instancia anterior se cierra por su propia señal antes de crear otra.
local previous=playerGui:FindFirstChild("RSWA_ColdWar_EnemyESP")
if previous then
    local closeSignal=previous:FindFirstChild("RSWA_Stop")
    if closeSignal and closeSignal:IsA("BindableEvent") then closeSignal:Fire() end
    if previous.Parent then previous:Destroy() end
end
local gui=make("ScreenGui",{Name="RSWA_ColdWar_EnemyESP",ResetOnSpawn=false,IgnoreGuiInset=true,
    DisplayOrder=1000,ZIndexBehavior=Enum.ZIndexBehavior.Sibling},playerGui)
local stopSignal=make("BindableEvent",{Name="RSWA_Stop"},gui)
local worldEffects=make("Folder",{Name="RSWA_ColdWar_LocalEffects"},Workspace)
local overlay=make("Frame",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,ZIndex=1},gui)
local panel=make("Frame",{Name="Panel",Size=UDim2.fromOffset(282,394),Position=UDim2.fromOffset(36,75),
    BackgroundColor3=THEME.Dark,BorderSizePixel=0,ClipsDescendants=true,ZIndex=5},gui)
round(panel,9)
local header=make("Frame",{Size=UDim2.new(1,0,0,42),BackgroundColor3=THEME.Surface,BorderSizePixel=0},panel)
make("TextLabel",{Position=UDim2.fromOffset(10,0),Size=UDim2.new(1,-80,1,0),BackgroundTransparency=1,
    Text="RSWA | COLD WAR | ENEMIGOS",TextColor3=THEME.Text,TextSize=11,Font=Enum.Font.GothamBold,
    TextXAlignment=Enum.TextXAlignment.Left},header)
local dragZone=make("TextButton",{Size=UDim2.new(1,-72,1,0),Text="",BackgroundTransparency=1,ZIndex=3},header)
local minimize=make("TextButton",{Position=UDim2.new(1,-64,0,9),Size=UDim2.fromOffset(26,24),Text="−",
    BackgroundColor3=RGB(38,45,59),TextColor3=THEME.Text,TextSize=15,BorderSizePixel=0,ZIndex=4},header)
local close=minimize:Clone();close.Position=UDim2.new(1,-32,0,9);close.Text="×";close.Parent=header
round(minimize,5);round(close,5)
local body=make("ScrollingFrame",{Position=UDim2.fromOffset(0,42),Size=UDim2.new(1,0,1,-42),
    BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=THEME.Accent,
    AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new()},panel)
make("UIPadding",{PaddingTop=UDim.new(0,8),PaddingBottom=UDim.new(0,8),PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8)},body)
make("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},body)
local hud=make("TextLabel",{AnchorPoint=V2(1,1),Position=UDim2.new(1,-14,1,-128),Size=UDim2.fromOffset(238,42),
    BackgroundColor3=THEME.Dark,BackgroundTransparency=.15,BorderSizePixel=0,Text="RSWA · esperando enemigos",
    TextColor3=THEME.Text,TextSize=11,TextWrapped=true,Font=Enum.Font.Gotham,ZIndex=3},gui)
round(hud,7)

local function hideEntry(entry)
    if entry.container then entry.container.Visible=false end
    if entry.highlight then entry.highlight.Enabled=false end
    entry.highlightWanted=false
end
local function removePlayer(player)
    local entry=cache[player];if not entry then return end
    if entry.container then entry.container:Destroy() end
    if entry.highlight then entry.highlight:Destroy() end
    cache[player]=nil
end
local function addPlayer(player) if player~=me and not cache[player] then cache[player]={} end end
for _,player in ipairs(Players:GetPlayers()) do addPlayer(player) end
listen(Players.PlayerAdded,addPlayer);listen(Players.PlayerRemoving,removePlayer)

local function createMark(entry)
    local container=make("Frame",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Visible=false},overlay)
    entry.container=container
    local function line()
        return make("Frame",{BackgroundColor3=THEME.Outline,BorderSizePixel=0,Visible=false},container)
    end
    local box=make("Frame",{BackgroundTransparency=1,BorderSizePixel=0,Visible=false},container)
    local stroke=make("UIStroke",{Color=THEME.Outline,Thickness=1.5},box)
    local corners={};for index=1,8 do corners[index]=line() end
    local function text()
        return make("TextLabel",{AnchorPoint=V2(.5,0),Size=UDim2.fromOffset(220,20),BackgroundTransparency=1,
            Text="",TextColor3=THEME.Text,TextStrokeColor3=RGB(0,0,0),TextStrokeTransparency=.12,
            Font=Enum.Font.GothamMedium,TextSize=12,Visible=false},container)
    end
    local dot=make("Frame",{AnchorPoint=V2(.5,.5),Size=UDim2.fromOffset(6,6),BackgroundColor3=THEME.Outline,
        BorderSizePixel=0,Visible=false},container);round(dot,3)
    local barBG=make("Frame",{BackgroundColor3=RGB(7,9,12),BorderSizePixel=0,Visible=false},container)
    local bar=make("Frame",{AnchorPoint=V2(0,1),BackgroundColor3=THEME.Accent,BorderSizePixel=0,Visible=false},container)
    entry.visual={box=box,stroke=stroke,corners=corners,name=text(),status=text(),dot=dot,barBG=barBG,bar=bar}
end

-- Geometria corporal en coordenadas de la raiz; se reutiliza entre actualizaciones.
local ESP_BODY_NAMES = {
    Head=true, HumanoidRootPart=true, Torso=true, UpperTorso=true, LowerTorso=true,
    ["Left Arm"]=true, ["Right Arm"]=true, ["Left Leg"]=true, ["Right Leg"]=true,
    LeftUpperArm=true, LeftLowerArm=true, LeftHand=true,
    RightUpperArm=true, RightLowerArm=true, RightHand=true,
    LeftUpperLeg=true, LeftLowerLeg=true, LeftFoot=true,
    RightUpperLeg=true, RightLowerLeg=true, RightFoot=true,
}
local ESP_SIGNS = {
    V3(-1,-1,-1), V3(1,-1,-1), V3(-1,1,-1), V3(1,1,-1),
    V3(-1,-1,1), V3(1,-1,1), V3(-1,1,1), V3(1,1,1),
}
local ESP_EDGES = {
    {1,2},{1,3},{2,4},{3,4},{5,6},{5,7},{6,8},{7,8},
    {1,5},{2,6},{3,7},{4,8},
}
local function espBodyBounds(entry, model, root)
    local now = os.clock()
    if not entry.bounds or entry.boundsRoot ~= root or now - entry.boundsTime >= 0.2 then
        local low = V3(math.huge,math.huge,math.huge)
        local high = V3(-math.huge,-math.huge,-math.huge)
        local count = 0
        for _, part in ipairs(model:GetChildren()) do
            if part:IsA("BasePart") and ESP_BODY_NAMES[part.Name] then
                local relative = root.CFrame:ToObjectSpace(part.CFrame)
                local half = part.Size * 0.5
                for _, sign in ipairs(ESP_SIGNS) do
                    local v = relative:PointToWorldSpace(half * sign)
                    low = V3(math.min(low.X,v.X),math.min(low.Y,v.Y),math.min(low.Z,v.Z))
                    high = V3(math.max(high.X,v.X),math.max(high.Y,v.Y),math.max(high.Z,v.Z))
                end
                if part.Name ~= "HumanoidRootPart" then count = count + 1 end
            end
        end
        local offset, size
        if count > 0 then
            offset, size = CFrame.new((low + high) * 0.5), high - low
        else
            local ok, cf, bounds = pcall(function() return model:GetBoundingBox() end)
            if not ok then return nil end
            offset, size = root.CFrame:ToObjectSpace(cf), bounds
        end
        entry.bounds = {offset=offset,size=size}
        entry.boundsRoot, entry.boundsTime = root, now
    end
    return root.CFrame * entry.bounds.offset, entry.bounds.size
end

-- Recortar las aristas contra un plano delante de la camara evita proyecciones
-- invertidas cuando una parte del personaje queda detras del observador.
local function espScreenBounds(entry, model, root, camera)
    local cf, size = espBodyBounds(entry, model, root)
    if not cf then return nil end
    local half, near = size * 0.5, 0.1
    local points, depth = {}, {}
    local minX,maxX,minY,maxY = math.huge,-math.huge,math.huge,-math.huge
    local count = 0
    local function include(world)
        local p = camera:WorldToViewportPoint(world)
        if p.Z <= 0 then return end
        minX,maxX = math.min(minX,p.X),math.max(maxX,p.X)
        minY,maxY = math.min(minY,p.Y),math.max(maxY,p.Y)
        count = count + 1
    end
    for index,sign in ipairs(ESP_SIGNS) do
        local world = cf:PointToWorldSpace(half * sign)
        points[index] = world
        depth[index] = -camera.CFrame:PointToObjectSpace(world).Z
        if depth[index] >= near then include(world) end
    end
    for _,edge in ipairs(ESP_EDGES) do
        local a,b = edge[1],edge[2]
        if (depth[a] >= near) ~= (depth[b] >= near) then
            local t = (near-depth[a]) / (depth[b]-depth[a])
            include(points[a]:Lerp(points[b],t))
        end
    end
    local viewport = camera.ViewportSize
    if count == 0 or maxX < 0 or minX > viewport.X or maxY < 0 or minY > viewport.Y then return nil end
    local left,right = clamp(minX,1,viewport.X-1),clamp(maxX,1,viewport.X-1)
    local top,bottom = clamp(minY,1,viewport.Y-1),clamp(maxY,1,viewport.Y-1)
    if right-left < 1 or bottom-top < 1 then return nil end
    return {left=left,right=right,top=top,bottom=bottom,width=right-left,height=bottom-top,center=(left+right)*0.5}
end

local function espCaption(value, limit)
    value = tostring(value):gsub("[%c]", " ")
    local ok, offset = pcall(utf8.offset,value,limit+1)
    if ok then return offset and value:sub(1,offset-1).."..." or value end
    value = value:gsub("[^%w%s%p]", "?")
    return #value > limit and value:sub(1,limit).."..." or value
end
local function espTextX(caption, size, desired, viewportWidth)
    local count = utf8.len(caption) or #caption
    local margin = math.min(viewportWidth*0.5, math.max(8,count*size*0.29))
    return clamp(desired,margin,viewportWidth-margin)
end

local function renderPlayer(player,entry,camera,reference,allowHighlight)
    local model=player.Character
    local hum=model and model:FindFirstChildOfClass("Humanoid")
    local root=getRoot(model)
    if not model or not model:IsDescendantOf(Workspace) or not hum or hum.Health<=0 or not root then return false,false end
    local distance=(root.Position-reference).Magnitude
    if distance>CFG.MaxDistance then return false,false end
    if entry.model~=model then
        entry.model=model;entry.bounds=nil
        if entry.highlight then entry.highlight:Destroy();entry.highlight=nil end
    end
    local rect=espScreenBounds(entry,model,root,camera)
    if not rect then return false,false end
    if not entry.container then createMark(entry) end
    local v=entry.visual
    local viewport=camera.ViewportSize
    local hp=clamp(hum.Health/math.max(1,hum.MaxHealth),0,1)
    local opacity=CFG.DistanceFade and clamp(1-.65*(distance/CFG.MaxDistance)^2,.35,1) or 1
    entry.container.Visible=true
    v.box.Visible=CFG.Boxes and not CFG.Corners
    v.box.Position=UDim2.fromOffset(rect.left,rect.top);v.box.Size=UDim2.fromOffset(rect.width,rect.height)
    v.stroke.Transparency=1-opacity
    local rx,ry=math.min(20,rect.width*.27),math.min(20,rect.height*.20)
    local coords={
        {rect.left,rect.top,rx,1.5},{rect.left,rect.top,1.5,ry},
        {rect.right-rx,rect.top,rx,1.5},{rect.right-1.5,rect.top,1.5,ry},
        {rect.left,rect.bottom-1.5,rx,1.5},{rect.left,rect.bottom-ry,1.5,ry},
        {rect.right-rx,rect.bottom-1.5,rx,1.5},{rect.right-1.5,rect.bottom-ry,1.5,ry},
    }
    for index,line in ipairs(v.corners) do
        local c=coords[index];line.Visible=CFG.Boxes and CFG.Corners
        line.Position=UDim2.fromOffset(c[1],c[2]);line.Size=UDim2.fromOffset(c[3],c[4]);line.BackgroundTransparency=1-opacity
    end
    local name=espCaption(player.DisplayName~="" and player.DisplayName or player.Name,30)
    local nameY=clamp(rect.top-21,2,math.max(2,viewport.Y-21))
    v.name.Text=name;v.name.Visible=CFG.Names
    v.name.Position=UDim2.fromOffset(espTextX(name,12,rect.center,viewport.X),nameY)
    v.name.Size=UDim2.fromOffset(math.min(220,viewport.X-4),20)
    local hpText=CFG.ActualHP and string.format("%.0f/%.0f HP",hum.Health,hum.MaxHealth) or string.format("%.0f%%",hp*100)
    local rangeText=string.format("%.0f studs",distance)
    local caption=CFG.Health and CFG.Distance and (hpText.." | "..rangeText) or (CFG.Health and hpText or rangeText)
    local statusY=rect.bottom+3
    if statusY+20>viewport.Y then statusY=math.max(2,rect.bottom-20) end
    if CFG.Names and math.abs(statusY-nameY)<19 then statusY=math.min(viewport.Y-20,nameY+20) end
    v.status.Text=caption;v.status.Visible=CFG.Health or CFG.Distance
    v.status.Position=UDim2.fromOffset(espTextX(caption,12,rect.center,viewport.X),statusY)
    v.status.Size=UDim2.fromOffset(math.min(220,viewport.X-4),20)
    for _,label in ipairs({v.name,v.status}) do label.TextTransparency=1-opacity;label.TextStrokeTransparency=1-opacity*.88 end
    local head=getHead(model)
    local p,visible
    if head then p,visible=camera:WorldToViewportPoint(head.Position) end
    v.dot.Visible=CFG.HeadDot and visible==true and p.Z>0
    if v.dot.Visible then v.dot.Position=UDim2.fromOffset(p.X,p.Y) end
    v.dot.BackgroundTransparency=1-opacity
    v.barBG.Visible=CFG.HealthBar and rect.left>=8;v.bar.Visible=v.barBG.Visible and hp>0
    v.barBG.Position=UDim2.fromOffset(rect.left-7,rect.top);v.barBG.Size=UDim2.fromOffset(4,rect.height)
    v.bar.Position=UDim2.fromOffset(rect.left-6,rect.bottom);v.bar.Size=UDim2.fromOffset(2,rect.height*hp)
    v.bar.BackgroundColor3=RGB(245,70,80):Lerp(RGB(70,242,122),hp)
    v.bar.BackgroundTransparency=1-opacity;v.barBG.BackgroundTransparency=1-opacity*.8
    if CFG.Silhouettes and allowHighlight then
        if not entry.highlight then
            entry.highlight=make("Highlight",{Name="EnemySilhouette",Adornee=model},worldEffects)
        end
        local mark=entry.highlight
        mark.FillColor=THEME.Enemy;mark.OutlineColor=THEME.Outline
        mark.FillTransparency=1-(1-CFG.FillTransparency/100)*opacity
        mark.OutlineTransparency=1-opacity
        mark.DepthMode=CFG.ThroughWalls and Enum.HighlightDepthMode.AlwaysOnTop or Enum.HighlightDepthMode.Occluded
        mark.Enabled=true;entry.highlightWanted=true
    end
    return true,entry.highlightWanted==true
end

local rowOrder=0
local function row(label)
    rowOrder=rowOrder+1
    local line=make("Frame",{LayoutOrder=rowOrder,Size=UDim2.new(1,0,0,32),BackgroundColor3=THEME.Surface,BorderSizePixel=0},body)
    round(line,5)
    make("TextLabel",{Position=UDim2.fromOffset(9,0),Size=UDim2.new(1,-110,1,0),BackgroundTransparency=1,
        Text=label,TextXAlignment=Enum.TextXAlignment.Left,TextColor3=THEME.Text,Font=Enum.Font.Gotham,TextSize=11},line)
    return line
end
local function toggle(label,key)
    local line=row(label)
    local button=make("TextButton",{Position=UDim2.new(1,-57,.5,-10),Size=UDim2.fromOffset(48,20),BorderSizePixel=0,
        Font=Enum.Font.GothamBold,TextSize=10},line);round(button,4)
    local function refresh()
        button.Text=CFG[key] and "SI" or "NO";button.BackgroundColor3=CFG[key] and RGB(35,112,105) or RGB(48,54,68)
        button.TextColor3=CFG[key] and THEME.Accent or THEME.Text
    end
    listen(button.Activated,function() CFG[key]=not CFG[key];refresh() end);refresh()
end
local function number(label,key,minimum,maximum,step)
    local line=row(label)
    local value=make("TextLabel",{Position=UDim2.new(1,-74,.5,-10),Size=UDim2.fromOffset(40,20),BackgroundTransparency=1,
        Text=tostring(CFG[key]),TextColor3=THEME.Accent,TextSize=11,Font=Enum.Font.GothamMedium},line)
    for _,definition in ipairs({{"−",-99,-step},{"+",-28,step}}) do
        local button=make("TextButton",{Position=UDim2.new(1,definition[2],.5,-10),Size=UDim2.fromOffset(20,20),Text=definition[1],
            BorderSizePixel=0,BackgroundColor3=RGB(38,45,59),TextColor3=THEME.Text,TextSize=12},line);round(button,4)
        listen(button.Activated,function() CFG[key]=clamp(CFG[key]+definition[3],minimum,maximum);value.Text=tostring(CFG[key]) end)
    end
end
toggle("Enemy ESP","Enabled")
toggle("Silueta roja","Silhouettes")
toggle("Silueta tras obstaculos","ThroughWalls")
number("Transparencia relleno","FillTransparency",0,90,5)
toggle("Nombres","Names");toggle("Vida","Health");toggle("HP actuales / maximos","ActualHP")
toggle("Distancia","Distance");toggle("Barra de vida","HealthBar");toggle("Punto de cabeza","HeadDot")
toggle("Cajas opcionales","Boxes");toggle("Cajas en esquinas","Corners");toggle("Atenuar por distancia","DistanceFade")
number("Distancia maxima","MaxDistance",100,3500,100)
number("Frecuencia Hz","UpdateRate",10,60,5)
number("Maximo de entidades","MaxEntities",10,100,10)
number("Maximo de siluetas","MaxHighlights",1,24,1)

local function stop()
    if not running then return end
    running=false
    for _,connection in ipairs(connections) do connection:Disconnect() end
    for player in pairs(cache) do removePlayer(player) end
    worldEffects:Destroy()
    if gui.Parent then gui:Destroy() end
end
listen(close.Activated,stop);listen(gui.Destroying,stop);listen(stopSignal.Event,stop)
local minimized=false
listen(minimize.Activated,function()
    minimized=not minimized;body.Visible=not minimized
    panel.Size=UDim2.fromOffset(282,minimized and 42 or 394);minimize.Text=minimized and "+" or "−"
end)
local dragging,startMouse,startPosition=false,nil,nil
listen(dragZone.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 then dragging=true;startMouse=input.Position;startPosition=panel.Position end
end)
listen(UIS.InputEnded,function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end end)
listen(UIS.WindowFocusReleased,function() dragging=false end)
listen(UIS.InputChanged,function(input)
    if not dragging or input.UserInputType~=Enum.UserInputType.MouseMovement then return end
    local delta=input.Position-startMouse
    local viewport=Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or V2(1280,720)
    panel.Position=UDim2.fromOffset(clamp(startPosition.X.Offset+delta.X,0,math.max(0,viewport.X-panel.AbsoluteSize.X)),
        clamp(startPosition.Y.Offset+delta.Y,0,math.max(0,viewport.Y-42)))
end)
local accumulator=0
listen(RunService.RenderStepped,function(dt)
    if not running then return end
    accumulator=accumulator+dt
    if accumulator<1/clamp(CFG.UpdateRate,10,60) then return end
    accumulator=0
    for _,entry in pairs(cache) do hideEntry(entry) end
    local camera=Workspace.CurrentCamera
    if not camera or camera.ViewportSize.X<4 or camera.ViewportSize.Y<4 then
        hud.Text="RSWA · esperando camara";return
    end
    local ownRoot=getRoot(me.Character)
    local reference=ownRoot and ownRoot.Position or camera.CFrame.Position
    local candidates={}
    if CFG.Enabled then
        for player,entry in pairs(cache) do
            local root=getRoot(player.Character)
            if root and isEnemy(player) then
                local distance=(root.Position-reference).Magnitude
                if distance<=CFG.MaxDistance then candidates[#candidates+1]={player=player,entry=entry,distance=distance} end
            end
        end
    end
    table.sort(candidates,function(a,b) return a.distance<b.distance end)
    local rendered,highlighted=0,0
    for _,candidate in ipairs(candidates) do
        if rendered>=CFG.MaxEntities then break end
        local visible,marked=renderPlayer(candidate.player,candidate.entry,camera,reference,highlighted<CFG.MaxHighlights)
        if visible then rendered=rendered+1 end
        if marked then highlighted=highlighted+1 end
    end
    -- No conservar instancias Highlight desactivadas fuera del presupuesto.
    for _,entry in pairs(cache) do
        if entry.highlight and not entry.highlightWanted then entry.highlight:Destroy();entry.highlight=nil end
    end
    hud.Size=UDim2.fromOffset(math.max(140,math.min(238,camera.ViewportSize.X-28)),42)
    hud.Position=UDim2.new(1,-14,1,-math.min(128,math.max(14,camera.ViewportSize.Y-56)))
    hud.Text=CFG.Enabled and string.format("RSWA · %d enemigos en pantalla\n%d siluetas · solo bando opuesto",rendered,highlighted) or "RSWA · ESP desactivado"
end)
