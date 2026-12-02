// 拦截自动重定向，手动处理 302（oauth authorize 需要从 Location 拿 code）。
// Adapted from Wow-CaiCai/Coda Core/API/Providers/QQMusicAuth.swift
// (ProviderNoRedirectDelegate, AGPL-3.0 project; MIT-lineage per
// ThirdPartyNotices/Beans-Music.md)。MeloX 移植改造：改名
// QQNoRedirectDelegate 并独立成文件，加 nonisolated。
import Foundation

nonisolated final class QQNoRedirectDelegate: NSObject, URLSessionTaskDelegate {
    nonisolated func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
