--!strict
-- Minimal signal for cross-system events (no yielding inside fire).

export type Connection = { Disconnect: (Connection) -> () }
export type Signal<T...> = {
	Connect: (Signal<T...>, (T...) -> ()) -> Connection,
	Fire: (Signal<T...>, T...) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local handlers: { [number]: (T...) -> () } = {}
	local nextId = 0
	local self = {} :: any
	function self.Connect(_: any, fn: (T...) -> ()): Connection
		nextId += 1
		local id = nextId
		handlers[id] = fn
		return {
			Disconnect = function()
				handlers[id] = nil
			end,
		} :: any
	end
	function self.Fire(_: any, ...: T...)
		for _, fn in handlers do
			task.spawn(fn, ...)
		end
	end
	return self
end

return Signal
