import Foundation

extension Workspace {
    func skills(for owner: UUID) -> [InstalledSkill] {
        (data.skills ?? []).filter { $0.owner == owner }.sorted { $0.current.name < $1.current.name }
    }

    func skill(for owner: UUID, prompt: String) -> SkillDocument? {
        guard let name = SkillDocument.command(prompt) else { return nil }
        return data.skills?.first { $0.owner == owner && $0.enabled && $0.current.name == name && $0.current.valid }?.current
    }

    func acceptSkill(_ doc: SkillDocument, owner: UUID) -> Bool {
        guard doc.valid else { return false }
        var item = skills(for: owner).first { $0.current.name == doc.name } ?? InstalledSkill(owner: owner, current: doc)
        item.replace(with: doc)
        return storeSkill(item)
    }

    @discardableResult func storeSkill(_ item: InstalledSkill, remove: Bool = false) -> Bool {
        let before = data.skills
        guard data.identity(for: item.owner) != nil else { return false }
        var list = (before ?? []).filter { $0.id != item.id }
        if !remove {
            guard list.count < 128, item.current.valid,
                  !list.contains(where: { $0.owner == item.owner && $0.current.name == item.current.name }) else {
                issue = String(localized: "Remove an unused skill or choose a different name.")
                return false
            }
            list.append(item)
        }
        data.skills = list
        guard save(changedSkill: item.id) else { data.skills = before; return false }
        return true
    }

    func validateSkill(_ chat: Conversation, prompt: String) -> Bool {
        guard !chat.isChannel, SkillDocument.command(prompt) != nil else { return true }
        guard skill(for: chat.agent.id, prompt: prompt) != nil else {
            issue = String(localized: "Choose an enabled skill for this identity.")
            return false
        }
        return true
    }
}
