--!strict
--[[
	ProfileSession: carrega e salva perfis com TRAVA DE SESSÃO.

	Módulo PURO: recebe o armazenamento, o relógio e o JobId por injeção, para
	ser testado com Lune simulando vários servidores ao mesmo tempo.

	Garantias:
	1. Só um servidor escreve no perfil de um jogador por vez (trava com JobId).
	2. Se a trava é de outro servidor e está "viva", o carregamento é recusado
	   (o jogador recebe "seus dados ainda estão salvando").
	3. Uma trava sem renovação por LOCK_TIMEOUT segundos é considerada morta
	   (servidor caiu) e pode ser assumida.
	4. Se outro servidor assumiu a trava, este servidor NÃO grava mais nada
	   (lostLock = true) e o jogador deve ser desconectado: isso impede duplicação.
	5. Falha de leitura NUNCA vira perfil novo: o jogador é desconectado.
	6. Perfil inválido nunca é gravado; o último estado bom permanece.

	Registro salvo por jogador:
	{ meta = { lock = { jobId, at }?, saveCount, updatedAt, lastBackupAt }, data = Profile }
]]

export type Store = {
	-- Lê o valor atual. ok = false se a chamada falhou (não confundir com "vazio").
	get: (self: Store, key: string) -> (boolean, any),
	-- Leitura-modificação-escrita atômica (UpdateAsync). A transformação devolve
	-- nil para cancelar a escrita. ok = false se a chamada falhou.
	update: (self: Store, key: string, transform: (old: any) -> any) -> (boolean, any),
}

export type Schema = {
	default: (now: number) -> any,
	migrate: (data: any) -> (any, string?),
	validate: (profile: any) -> (boolean, string?),
	deepCopy: <T>(value: T) -> T,
}

export type LoadStatus =
	"ok"
	| "new"
	| "locked"
	| "error"
	| "corrupt"
	| "newer_version"
	| "missing_migration"
	| "migration_failed"
	| "invalid"

export type SaveStatus = "ok" | "error" | "lost_lock" | "invalid" | "released"

export type Session = {
	key: string,
	data: any,
	released: boolean,
	lostLock: boolean,
	lastSavedAt: number,
}

export type Options = {
	store: Store,
	backupStore: Store?,
	schema: Schema,
	jobId: string,
	now: () -> number,
	lockTimeout: number?,
	backupInterval: number?,
}

local ProfileSession = {}
ProfileSession.__index = ProfileSession

ProfileSession.DEFAULT_LOCK_TIMEOUT = 300 -- 5 autosaves de 60 s sem renovar
ProfileSession.DEFAULT_BACKUP_INTERVAL = 24 * 60 * 60

export type Manager = typeof(setmetatable(
	{} :: {
		_store: Store,
		_backupStore: Store?,
		_schema: Schema,
		_jobId: string,
		_now: () -> number,
		_lockTimeout: number,
		_backupInterval: number,
		_pendingBackupAt: { [string]: number },
	},
	ProfileSession
))

function ProfileSession.new(options: Options): Manager
	return setmetatable({
		_store = options.store,
		_backupStore = options.backupStore,
		_schema = options.schema,
		_jobId = options.jobId,
		_now = options.now,
		_lockTimeout = options.lockTimeout or ProfileSession.DEFAULT_LOCK_TIMEOUT,
		_backupInterval = options.backupInterval or ProfileSession.DEFAULT_BACKUP_INTERVAL,
		_pendingBackupAt = {},
	}, ProfileSession)
end

function ProfileSession.load(self: Manager, key: string): (Session?, LoadStatus)
	local now = self._now()
	local schema = self._schema
	local jobId = self._jobId
	local lockTimeout = self._lockTimeout
	local status: LoadStatus = "error"

	-- A transformação pode ser chamada mais de uma vez pelo Roblox; por isso o
	-- resultado é decidido de novo a cada chamada e guardado em "status".
	local ok, record = self._store:update(key, function(old: any): any
		if old == nil then
			status = "new"
			return {
				meta = {
					lock = { jobId = jobId, at = now },
					saveCount = 0,
					updatedAt = now,
					lastBackupAt = 0,
				},
				data = schema.default(now),
			}
		end
		if type(old) ~= "table" or type(old.data) ~= "table" or type(old.meta) ~= "table" then
			status = "corrupt"
			return nil
		end
		local lock = old.meta.lock
		if
			type(lock) == "table"
			and lock.jobId ~= jobId
			and (now - (lock.at or 0)) < lockTimeout
		then
			status = "locked"
			return nil
		end
		local migrated, err = schema.migrate(old.data)
		if migrated == nil then
			status = (err or "invalid") :: any
			return nil
		end
		old.data = migrated
		old.meta.lock = { jobId = jobId, at = now }
		old.meta.updatedAt = now
		status = "ok"
		return old
	end)

	if not ok then
		return nil, "error"
	end
	if status ~= "ok" and status ~= "new" then
		return nil, status
	end
	if type(record) ~= "table" or type(record.data) ~= "table" then
		return nil, "error"
	end

	local session: Session = {
		key = key,
		data = schema.deepCopy(record.data),
		released = false,
		lostLock = false,
		lastSavedAt = now,
	}

	self:_maybeBackup(key, record)
	return session, status
end

function ProfileSession._maybeBackup(self: Manager, key: string, record: any)
	local backupStore = self._backupStore
	if not backupStore then
		return
	end
	local now = self._now()
	local last = (record.meta and record.meta.lastBackupAt) or 0
	if now - last < self._backupInterval then
		return
	end
	local snapshot = self._schema.deepCopy(record.data)
	local ok = backupStore:update(key, function(_old: any): any
		return { at = now, data = snapshot }
	end)
	if ok then
		-- A data do último backup é gravada junto com o próximo salvamento.
		record.meta.lastBackupAt = now
		self._pendingBackupAt[key] = now
	end
end

-- Salva o perfil. Com release = true, também solta a trava (saída do jogador).
function ProfileSession.save(self: Manager, session: Session, release: boolean?): SaveStatus
	if session.released then
		return "released"
	end
	if session.lostLock then
		return "lost_lock"
	end
	local schema = self._schema
	local valid, _reason = schema.validate(session.data)
	if not valid then
		return "invalid"
	end

	local now = self._now()
	local jobId = self._jobId
	local snapshot = schema.deepCopy(session.data)
	local backupAt = self._pendingBackupAt[session.key]
	local status: SaveStatus = "error"

	local ok = self._store:update(session.key, function(old: any): any
		if type(old) ~= "table" or type(old.meta) ~= "table" then
			status = "lost_lock"
			return nil
		end
		local lock = old.meta.lock
		if type(lock) ~= "table" or lock.jobId ~= jobId then
			status = "lost_lock"
			return nil
		end
		old.data = snapshot
		old.meta.lock = if release then nil else { jobId = jobId, at = now }
		old.meta.updatedAt = now
		old.meta.saveCount = (old.meta.saveCount or 0) + 1
		if backupAt then
			old.meta.lastBackupAt = backupAt
		end
		status = "ok"
		return old
	end)

	if not ok then
		return "error"
	end
	if status == "lost_lock" then
		session.lostLock = true
		return "lost_lock"
	end
	if status == "ok" then
		session.lastSavedAt = now
		self._pendingBackupAt[session.key] = nil
		if release then
			session.released = true
		end
	end
	return status
end

return ProfileSession
