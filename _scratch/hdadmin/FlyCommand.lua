local createVector = vector.create
local HDAdminMain = _G.HDAdminMain

local function setCollisionGroupRecursive(folder, collisionGroupRecursive)
	for _, part in pairs(folder:GetDescendants()) do
		if part:IsA("BasePart") then
			HDAdminMain.physicsService:SetPartCollisionGroup(part, collisionGroupRecursive)
		end
	end
end

return {
	Fly = function(_, p, p2)
		local v = p == "fly2" and "Sit" or "PlatformStand"
		local hrp = HDAdminMain:GetModule("cf"):GetHRP()
		local humanoid = HDAdminMain:GetModule("cf"):GetHumanoid()
		if hrp and humanoid then
			local bodyPosition = Instance.new("BodyPosition")
			bodyPosition.MaxForce = createVector(1e999, 1e999, 1e999)
			bodyPosition.Position = hrp.Position + createVector(0, 4, 0)
			bodyPosition.Name = "HDAdminFlyForce"
			bodyPosition.Parent = hrp
			local bodyGyro = Instance.new("BodyGyro")
			bodyGyro.D = 50
			bodyGyro.MaxTorque = createVector(1e999, 1e999, 1e999)
			if p2 then
				bodyGyro.P = 2000
			else
				bodyGyro.P = 200
			end

			bodyGyro.Name = "HDAdminFlyGyro"
			bodyGyro.CFrame = hrp.CFrame
			bodyGyro.Parent = hrp
			local v2 = 0
			local count = 0
			if p2 then
				setCollisionGroupRecursive(workspace, "Group1")
				setCollisionGroupRecursive(HDAdminMain.player.Character, "Group2")
			end

			local lastTime = tick()
			local position = hrp.Position
			repeat
				local elapsed = tick() - lastTime
				local unit = (HDAdminMain.camera.Focus.p - HDAdminMain.camera.CFrame.p).unit
				local commandSpeed = HDAdminMain.commandSpeeds[p]
				local nextMovement, v3 = HDAdminMain:GetModule("cf"):GetNextMovement(elapsed, commandSpeed * 10)
				local position2 = hrp.Position
				local v4 = CFrame.new(position2, position2 + unit) * nextMovement
				local v5 = 750 + commandSpeed * 0.2
				if p2 then
					v5 /= 2
				end

				local v6
				if nextMovement.p == Vector3.new() then
					count += 1
					v6 = 1
					if (hrp.Position - position).magnitude > 6 and count >= 4 then
						bodyPosition.Position = hrp.Position
					end
				else
					bodyPosition.D = v5
					v6 = v2 + 1
					bodyPosition.Position = v4.p
					count = 0
				end

				v2 = math.abs(v6) > 25 and 25 or v6
				if bodyPosition.D == v5 then
					local _ = v2 * v3.X * -0.5
					local v7 = p2 and 0 or v2 * v3.Z
					bodyGyro.CFrame = v4 * CFrame.Angles(math.rad(v7), 0, 0)
				end

				lastTime = tick()
				position = hrp.Position
				humanoid[v] = true
				wait()
			until not (HDAdminMain.commandsActive[p] and humanoid and hrp)

			bodyPosition:Destroy()
			bodyGyro:Destroy()
			if humanoid then
				humanoid[v] = false
			end

			if p2 then
				setCollisionGroupRecursive(workspace, "Group3")
			end
		end

		HDAdminMain.commandsActive[p] = nil
	end
}