import Darwin

protocol ServiceControlProtocol {
    /// SIGTERM this user's processes with these names; launchd relaunches them on demand.
    func restart(_ names: [String])
}

struct ServiceControl: ServiceControlProtocol {
    /// One pass over the process list, filtered by UID first. No shell, no extra process.
    func pids(named names: Set<String>) -> [pid_t] {
        let uid = getuid()
        let capacity = Int(proc_listallpids(nil, 0)) + 32
        var all = [pid_t](repeating: 0, count: capacity)
        let n = Int(proc_listallpids(&all, Int32(capacity * MemoryLayout<pid_t>.stride)))
        var info = proc_bsdshortinfo()
        let infoSize = Int32(MemoryLayout<proc_bsdshortinfo>.stride)
        var nameBuf = [UInt8](repeating: 0, count: 64)
        var result: [pid_t] = []
        for pid in all.prefix(max(0, n)) where pid > 0 {
            guard proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, infoSize) == infoSize,
                  info.pbsi_uid == uid else { continue }
            let len = Int(proc_name(pid, &nameBuf, UInt32(nameBuf.count)))
            if len > 0, names.contains(String(decoding: nameBuf[..<len], as: UTF8.self)) { result.append(pid) }
        }
        return result
    }

    func restart(_ names: [String]) {
        for pid in pids(named: Set(names)) where kill(pid, SIGTERM) != 0 {
            Log.guardian.error("kill \(pid) failed: errno \(errno)")
        }
    }
}
