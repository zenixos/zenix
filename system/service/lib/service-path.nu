const DATA_DIR = (path self | path dirname | path dirname | path join "data")

export const PID_FILE = ($DATA_DIR | path join "server.pid")
export const LOG_FILE = ($DATA_DIR | path join "server.log")
export const CACHE_DIR = ($DATA_DIR | path join "cache")
export const CACHE_FILE = ($DATA_DIR | path join "cache/services.yaml")
