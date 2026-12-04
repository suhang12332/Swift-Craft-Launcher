//
//  YggdrasilModels.swift
//  CommonFeature
//
//  © 2025 Swift Craft Launcher Team. All rights reserved.
//

import Foundation

/// Identifies a Yggdrasil profile parser implementation.
enum YggdrasilProfileParserID: String, Codable, CaseIterable, Identifiable {
    case littleskin
    case mua
    case ely

    var id: String { rawValue }
}

struct YggdrasilServerConfig: Codable, Equatable, Hashable {
    /// The display name for this server in the UI.
    var name: String
    var baseURL: URL
    var clientId: String?
    var clientSecret: String?
    var usesPKCE: Bool = false
    var redirectURI: URL
    var authorizePath: String
    var tokenPath: String
    var profilePath: String
    var scope: String
    var parserId: YggdrasilProfileParserID
    var token: String

    init(
        name: String,
        baseURL: URL,
        clientId: String? = nil,
        clientSecret: String? = nil,
        usesPKCE: Bool = false,
        redirectURI: URL,
        authorizePath: String,
        tokenPath: String,
        profilePath: String,
        scope: String,
        parserId: YggdrasilProfileParserID,
        token: String,
    ) {
        self.name = name
        self.baseURL = baseURL
        self.clientId = clientId
        self.clientSecret = clientSecret
        self.usesPKCE = usesPKCE
        self.redirectURI = redirectURI
        self.authorizePath = authorizePath
        self.tokenPath = tokenPath
        self.profilePath = profilePath
        self.scope = scope.trimmingCharacters(in: .whitespacesAndNewlines)
        self.parserId = parserId
        self.token = token
    }

    /// The full authorize URL derived from the base URL and authorize path.
    var authorizeURL: URL {
        baseURL.appendingPathComponent(authorizePath)
    }

    /// Builds the authorization URL, optionally including PKCE parameters.
    func authorizationURL(pkce: OAuth2PKCE? = nil) -> URL? {
        guard var components = URLComponents(url: authorizeURL, resolvingAgainstBaseURL: false) else {
            return nil
        }

        var items: [URLQueryItem] = [
            URLQueryItem(name: "redirect_uri", value: redirectURI.absoluteString),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "prompt", value: "consent"),
        ]

        if let clientId {
            items.append(URLQueryItem(name: "client_id", value: clientId))
        }

        if !scope.isEmpty {
            items.append(URLQueryItem(name: "scope", value: scope))
        }

        if let pkce {
            items.append(URLQueryItem(name: "code_challenge", value: pkce.challenge))
            items.append(URLQueryItem(name: "code_challenge_method", value: "S256"))
        }

        components.queryItems = items
        return components.url
    }

    /// The full token URL derived from the base URL and token path.
    var tokenURL: URL {
        baseURL.appendingPathComponent(tokenPath)
    }

    /// The full profile URL derived from the base URL and profile path.
    /// When `profileId` is provided it is appended as an additional path component.
    func profileURL(for profileId: String? = nil) -> URL {
        let url = baseURL.appendingPathComponent(profilePath)
        guard let profileId else {
            return url
        }
        return url.appendingPathComponent(profileId)
    }

    var minecraftTokenURL: URL {
        baseURL.appendingPathComponent(token)
    }
}

struct YggdrasilProfile: Codable, Equatable {
    let id: String
    let name: String
    let skins: [Skin]
    let capes: [Cape]?

    let accessToken: String
    let refreshToken: String
    let serverBaseURL: String
}

struct YggdrasilProfileCandidate: Codable, Equatable {
    let id: String
    let name: String
    let skins: [Skin]
    let capes: [Cape]?

    init(id: String, name: String, skins: [Skin] = [], capes: [Cape]? = nil) {
        self.id = id
        self.name = name
        self.skins = skins
        self.capes = capes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        skins = (try? container.decode([Skin].self, forKey: .skins)) ?? []
        capes = try? container.decode([Cape].self, forKey: .capes)
    }
}

/// The current state of the Yggdrasil authentication flow.
typealias YggdrasilAuthState = AuthFlowState<YggdrasilProfile>
