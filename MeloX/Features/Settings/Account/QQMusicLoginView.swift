import SwiftUI

/// QQ 音乐扫码登录通道（对齐 Coda `PlatformLoginSheet`）。
enum QQMusicLoginChannel: String, CaseIterable, Identifiable {
    case qq
    case wechat
    case musicApp

    var id: String { rawValue }

    var name: String {
        switch self {
        case .qq: "QQ"
        case .wechat: "微信"
        case .musicApp: "QQ音乐"
        }
    }

    var scanHint: String {
        switch self {
        case .qq: "请使用 QQ 扫描二维码并确认登录"
        case .wechat: "请使用微信扫码并确认登录"
        case .musicApp: "请使用 QQ 音乐 App 扫码并确认登录"
        }
    }
}

/// 三通道扫码登录（QQ / 微信 / QQ 音乐 App）。成功后把凭据导入
/// `QQMusicAuthStore.shared`（Keychain 持久化），并将 Cookie 头写入
/// `settings.cookie` 触发各 `.task(id: settings.cookie)` 的账号刷新。
struct QQMusicLoginView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(LibraryStore.self) private var library

    @State private var channel: QQMusicLoginChannel = .qq
    @State private var qrImage: UIImage?
    @State private var status = "正在获取二维码…"
    @State private var refresh = UUID()
    /// 扫码用临时会话（成功后导入共享存储，不单独持久化）。
    @State private var scanStore = QQMusicAuthStore(persistsSession: false)
    @State private var musicAppQR: QQMusicAdditionalLogin.MusicAppQR?

    var body: some View {
        VStack(spacing: 16) {
            Picker("扫码方式", selection: $channel) {
                ForEach(QQMusicLoginChannel.allCases) { channel in
                    Text(channel.name).tag(channel)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 24)

            Text(channel.scanHint)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            ZStack {
                if let qrImage {
                    Image(uiImage: qrImage)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: 190, height: 190)
                        .clipShape(.rect(cornerRadius: 12))
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.quaternary.opacity(0.4))
                        .frame(width: 190, height: 190)
                        .overlay {
                            ProgressView()
                        }
                }
            }
            .padding(.horizontal, 24)

            Text(status)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Button("刷新二维码") {
                refresh = UUID()
            }
            .font(.footnote)

            Button("ui.common.cancel", role: .cancel) {
                dismiss()
            }
            .font(.footnote)
            .padding(.bottom, 12)
        }
        .padding(.top, 20)
        .frame(maxWidth: 360)
        .navigationTitle("ui.settings.account.login")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("ui.common.cancel", role: .cancel) {
                    dismiss()
                }
            }
        }
        .task(id: refresh) {
            await run()
        }
        .onChange(of: channel) { _, _ in
            refresh = UUID()
        }
    }

    private func run() async {
        qrImage = nil
        musicAppQR = nil
        status = "正在获取二维码…"
        do {
            switch channel {
            case .qq:
                let data = try await scanStore.fetchQRCode()
                try Task.checkCancellation()
                qrImage = UIImage(data: data)
                status = "等待扫码"
                try await pollQQ()
            case .wechat:
                let result = try await QQMusicAdditionalLogin.wechat(
                    onImage: { data in
                        qrImage = UIImage(data: data)
                        status = "等待使用微信扫码"
                    },
                    onScanned: {
                        status = "已扫码，请在微信中确认"
                    }
                )
                try Task.checkCancellation()
                await finish(credentials: result.credentials, nickname: result.nickname)
            case .musicApp:
                let qr = try await QQMusicAdditionalLogin.createMusicAppQR()
                try Task.checkCancellation()
                musicAppQR = qr
                qrImage = UIImage(data: qr.image)
                status = "等待使用 QQ 音乐 App 扫码"
                try await waitMusicApp(qr)
            }
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled {
                status = error.localizedDescription
            }
        }
    }

    /// QQ 通道轮询（3 秒间隔；容忍后台切换带来的瞬时网络失败）。
    private func pollQQ() async throws {
        var failures = 0
        while !Task.isCancelled {
            try await Task.sleep(for: .seconds(3))
            do {
                switch try await scanStore.poll() {
                case .waiting:
                    status = "等待扫码"
                case .scanned:
                    status = "已扫码，请在 QQ 中确认"
                case .expired:
                    status = "二维码已过期，请刷新"
                    return
                case .error(let message):
                    status = message
                    return
                case .success(let nickname):
                    await finish(
                        credentials: scanStore.exportedCredentials,
                        nickname: nickname
                    )
                    return
                }
                failures = 0
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                failures += 1
                if failures >= 15 {
                    throw error
                }
            }
        }
    }

    /// QQ 音乐 App 通道（MQTT 等待确认）。
    private func waitMusicApp(_ qr: QQMusicAdditionalLogin.MusicAppQR) async throws {
        var failures = 0
        while !Task.isCancelled {
            if qr.isExpired {
                status = "二维码已过期，请刷新"
                return
            }
            do {
                let result = try await QQMusicAdditionalLogin.waitMusicApp(
                    qr,
                    onSubscribed: {
                        failures = 0
                        status = "等待使用 QQ 音乐 App 扫码"
                    },
                    onScanned: {
                        status = "已扫码，请在 QQ 音乐 App 中确认"
                    }
                )
                try Task.checkCancellation()
                await finish(credentials: result.credentials, nickname: result.nickname)
                return
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                failures += 1
                if failures >= 15 {
                    throw error
                }
                try await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func finish(credentials: [String: String], nickname: String) async {
        let shared = QQMusicAuthStore.shared
        shared.importCookies(credentials, nickname: nickname)
        settings.cookie = shared.cookieHeader
        await library.refresh(force: true)
        dismiss()
    }
}
