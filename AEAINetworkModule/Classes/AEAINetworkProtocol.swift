//
//  AEAINetworkProtocol.swift
//  AEAINetworkModule
//
//  Created on 2026/04/15.
//

import Foundation
import AEModuleCenter

/// AEAI 网络能力协议
/// 定义网络模块对外提供的能力接口
/// 继承 AEModuleProtocol，使其可以被 AEModuleCenter 管理
public protocol AEAINetworkProtocol: AEModuleProtocol {

    // MARK: - Send Methods

    /// 发送数据（同步，等待发送完成）
    /// - Parameter data: 要发送的数据字典
    /// - Returns: 发送结果
    @discardableResult
    func send(data: [String: Any]) -> AENetworkSendResult

    /// 异步发送数据
    /// - Parameters:
    ///   - data: 要发送的数据字典
    ///   - completion: 完成回调（可选）
    func sendAsync(data: [String: Any], completion: ((AENetworkSendResult) -> Void)?)

    // MARK: - Listener Management

    /// 注册消息监听者
    /// - Parameter listener: 监听者实例
    func addListener(_ listener: AENetworkMessageListener)

    /// 移除消息监听者
    /// - Parameter listener: 监听者实例
    func removeListener(_ listener: AENetworkMessageListener)

    /// 移除所有监听者
    func removeAllListeners()

    /// 获取监听者数量
    var listenerCount: Int { get }

    // MARK: - Connection Status

    /// 获取网络连接状态
    var isConnected: Bool { get }
}
