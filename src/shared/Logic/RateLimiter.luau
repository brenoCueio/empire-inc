--!strict
--[[
	RateLimiter: limita quantas chamadas cada jogador faz por segundo
	("balde de fichas"). O relógio é injetado para os testes.
	Módulo PURO (testado com Lune).
]]

local RateLimiter = {}
RateLimiter.__index = RateLimiter

type Bucket = { tokens: number, updatedAt: number }

export type Limiter = typeof(setmetatable(
	{} :: { capacity: number, refillPerSecond: number, buckets: { [any]: Bucket } },
	RateLimiter
))

-- capacity: rajada máxima; refillPerSecond: chamadas sustentadas por segundo.
function RateLimiter.new(capacity: number, refillPerSecond: number): Limiter
	return setmetatable(
		{ capacity = capacity, refillPerSecond = refillPerSecond, buckets = {} },
		RateLimiter
	)
end

function RateLimiter.allow(self: Limiter, key: any, now: number): boolean
	local bucket = self.buckets[key]
	if not bucket then
		bucket = { tokens = self.capacity, updatedAt = now }
		self.buckets[key] = bucket
	end
	local elapsed = math.max(0, now - bucket.updatedAt)
	bucket.tokens = math.min(self.capacity, bucket.tokens + elapsed * self.refillPerSecond)
	bucket.updatedAt = now
	if bucket.tokens >= 1 then
		bucket.tokens -= 1
		return true
	end
	return false
end

-- Libera a memória quando o jogador sai.
function RateLimiter.forget(self: Limiter, key: any)
	self.buckets[key] = nil
end

return RateLimiter
