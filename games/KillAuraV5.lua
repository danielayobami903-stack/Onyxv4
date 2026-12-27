--[[
    ONYXV4 - KILLAURAV5
    Independent hit-timing telemetry module.

    This module is separate from the existing KillAura implementations.
    It records damage events already observed by the client and reports
    timing statistics. It does not send attack requests or automate hits.
]]

return function(vape, vapeEvents, lplr)
    if not vape or not vape.Categories or not vape.Categories.Blatant then
        error('[KillAuraV5] Vape Blatant category is unavailable')
    end

    local samples = {}
    local windowSeconds = 10
    local maxSamples = 64
    local lastHitAt = 0
    local totalHits = 0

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
        local interval = lastHitAt > 0 and (now - lastHitAt) or nil

        totalHits += 1
        lastHitAt = now

        table.insert(samples, {
            time = now,
            interval = interval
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
            local interval = sample.interval
            if interval and interval > 0 then
                table.insert(intervals, interval)
                sum += interval
                minimum = math.min(minimum, interval)
                maximum = math.max(maximum, interval)
            end
        end

        table.sort(intervals)

        local count = #intervals
        local average = count > 0 and sum / count or 0
        local median = count > 0 and intervals[math.floor((count + 1) / 2)] or 0
        local p95 = count > 0 and intervals[math.max(1, math.ceil(count * 0.95))] or 0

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

    local KillAuraV5

    KillAuraV5 = vape.Categories.Blatant:CreateModule({
        Name = 'KillAuraV5',
        Tooltip = 'Standalone hit-timing monitor. Displays observed hit intervals; does not automate attacks.',
        Function = function(callback)
            if not callback then
                table.clear(samples)
                lastHitAt = 0
                return
            end

            local event = vapeEvents and vapeEvents.EntityDamageEvent
            if not event then
                warn('[KillAuraV5] EntityDamageEvent is unavailable')
                KillAuraV5:Toggle()
                return
            end

            KillAuraV5:Clean(event.Event:Connect(function(damage)
                if type(damage) ~= 'table' then
                    return
                end

                local character = lplr and lplr.Character
                local attacker = damage.fromEntity
                local victim = damage.entityInstance

                if not character or not victim or victim == character then
                    return
                end

                if attacker == character or attacker == lplr then
                    if damage.damageType == nil or damage.damageType == 0 then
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
    end

    return KillAuraV5
end
