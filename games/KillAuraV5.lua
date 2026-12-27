--[[
    ONYXV4 - KILLAURAV5
    Standalone hit-timing telemetry module.

    This module is intentionally independent from the existing KillAura,
    KillAuraV2 and KillAuraV3 implementations. It observes locally
    generated damage events and reports timing statistics; it does not
    send attack requests or automate combat.
    
    Load this chunk from the game's existing module loader after vape,
    vapeEvents and lplr have been initialized.
]]

run(function()
    local samples = {}
    local windowSeconds = 10
    local maxSamples = 64
    local lastHitAt = 0
    local totalHits = 0
    local lastResetAt = os.clock()

    local function prune(now)
        while samples[1] and now - samples[1].time > windowSeconds do
            table.remove(samples, 1)
        end

        while #samples > maxSamples do
            table.remove(samples, 1)
        end
    end

    local function recordHit()
        local now = os.clock()
        local delta = lastHitAt > 0 and (now - lastHitAt) or nil

        totalHits += 1
        lastHitAt = now

        table.insert(samples, {
            time = now,
            delta = delta
        })

        prune(now)
    end

    local function getStats()
        local now = os.clock()
        prune(now)

        local intervals = {}
        local sum = 0
        local minimum = math.huge
        local maximum = 0

        for _, sample in ipairs(samples) do
            if sample.delta and sample.delta > 0 then
                table.insert(intervals, sample.delta)
                sum += sample.delta
                minimum = math.min(minimum, sample.delta)
                maximum = math.max(maximum, sample.delta)
            end
        end

        local count = #intervals
        local average = count > 0 and (sum / count) or 0

        table.sort(intervals)

        local median = count > 0
            and intervals[math.floor((count + 1) / 2)]
            or 0

        local p95 = count > 0
            and intervals[math.max(1, math.ceil(count * 0.95))]
            or 0

        local recentHits = 0
        for _, sample in ipairs(samples) do
            if now - sample.time <= windowSeconds then
                recentHits += 1
            end
        end

        return {
            Hits = recentHits,
            Total = totalHits,
            Average = average,
            Median = median,
            P95 = p95,
            Minimum = minimum == math.huge and 0 or minimum,
            Maximum = maximum
        }
    end

    local KillAuraV5 = vape.Categories.Blatant:CreateModule({
        Name = 'KillAuraV5',
        Tooltip = 'Independent hit-timing telemetry. Tracks observed hit intervals without sending attacks.',
        Function = function(callback)
            if not callback then
                table.clear(samples)
                lastHitAt = 0
                return
            end

            if not vapeEvents or not vapeEvents.EntityDamageEvent then
                warn('[KillAuraV5] EntityDamageEvent is unavailable.')
                KillAuraV5:Toggle()
                return
            end

            KillAuraV5:Clean(vapeEvents.EntityDamageEvent.Event:Connect(function(damageTable)
                if type(damageTable) ~= 'table' then
                    return
                end

                local character = lplr and lplr.Character
                local attacker = damageTable.fromEntity
                local victim = damageTable.entityInstance

                if not character or not victim or victim == character then
                    return
                end

                if attacker == character or attacker == lplr then
                    if damageTable.damageType == nil or damageTable.damageType == 0 then
                        recordHit()
                    end
                end
            end))
        end
    })

    KillAuraV5.ExtraText = function()
        if not KillAuraV5.Enabled then
            return ''
        end

        local stats = getStats()
        return string.format('%dh | %.0fms', stats.Hits, stats.Average * 1000)
    end

    KillAuraV5.GetTimingStats = getStats
    KillAuraV5.ResetTimingStats = function()
        table.clear(samples)
        totalHits = 0
        lastHitAt = 0
        lastResetAt = os.clock()
    end

    store.KillAuraV5 = KillAuraV5
end)
