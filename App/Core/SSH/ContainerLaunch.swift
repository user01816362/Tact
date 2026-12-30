import Foundation

struct ContainerLaunch: Sendable {
    let image: String
    let name: String

    init?(registry: String, repository: String, tag: String, id: UUID = UUID()) {
        guard registry == "docker.io" || registry == "ghcr.io",
              repository.wholeMatch(of: #/[a-z0-9]+(?:[._-][a-z0-9]+)*(?:\/[a-z0-9]+(?:[._-][a-z0-9]+)*){1,3}/#) != nil,
              repository.utf8.count <= 255,
              tag.wholeMatch(of: #/[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}/#) != nil else { return nil }
        image = registry + "/" + repository + ":" + tag
        name = "tact-" + id.uuidString.lowercased()
    }

    var installCommand: String {
        "docker image pull --quiet " + image + " && docker image inspect --format '{{.Id}}' " + image
    }

    func command(profile: UUID, owner: UUID) -> String {
        launch(options: " --label " + ManagedContainer.label(profile: profile, owner: owner))
    }

    var command: String { launch(options: "") }

    private func launch(options: String) -> String {
        "docker container run --detach" + options + " --pull=always --name " + name
            + " --network=none --cap-drop=ALL --security-opt=no-new-privileges"
            + " --memory=512m --cpus=1 --pids-limit=128 --entrypoint /bin/sh "
            + image + " -c 'while sleep 3600; do :; done'"
    }
}
