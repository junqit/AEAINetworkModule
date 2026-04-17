//
//  AEAINetworkModule.swift
//  AEAINetworkModule
//
//  Created on 2026/04/15.
//

import Foundation
import AEModuleCenter
import AENetworkEngine

/// AEAI 网络模块 - 负责初始化和管理 UDP 网络连接
public class AEAINetworkModule: NSObject, AEModuleProtocol, AEAINetworkProtocol {

    // MARK: - Properties

    /// 网络管理器实例
    private let networkManager: AEUDPNetworkManager

    /// 发送队列
    private var sendQueue: AENetworkSendQueue?

    /// 监听者管理器
    private let listenerManager: AENetworkListenerManager

    /// 网络配置
    private var networkConfig: AEUDPSocketConfig?

    /// 是否已初始化
    private var isInitialized: Bool = false

    /// 初始化锁
    private let initLock = NSLock()

    // MARK: - Initialization

    public override init() {
        self.networkManager = AEUDPNetworkManager()
        self.listenerManager = AENetworkListenerManager()
        super.init()
    }

    // MARK: - Configuration

    /// 配置网络参数
    /// - Parameter config: UDP Socket 配置
    /// - Returns: 自身实例，支持链式调用
    @discardableResult
    public func configure(with config: AEUDPSocketConfig) -> Self {
        self.networkConfig = config
        return self
    }

    /// 配置网络参数（便捷方法）
    /// - Parameters:
    ///   - serverHost: 服务器地址
    ///   - serverPort: 服务器端口
    /// - Returns: 自身实例，支持链式调用
    @discardableResult
    public func configure(serverHost: String, serverPort: UInt16 = 9999) -> Self {
        let config = AEUDPSocketConfig(serverHost: serverHost, serverPort: serverPort)
        return configure(with: config)
    }

    // MARK: - AEModuleProtocol - macOS

#if os(macOS)
    /// Application 启动完成 (macOS)
    public func applicationDidFinishLaunching(_ notification: Notification) {
        initializeNetwork()
    }

    /// Application 将要终止 (macOS)
    public func applicationWillTerminate(_ notification: Notification) {
        shutdownNetwork()
    }
#endif

    // MARK: - AEModuleProtocol - iOS

#if os(iOS)
    /// Application 启动完成 (iOS)
    public func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        initializeNetwork()
        return true
    }

    /// Application 将要终止 (iOS)
    public func applicationWillTerminate(_ application: UIApplication) {
        shutdownNetwork()
    }

    /// Application 进入后台 (iOS)
    public func applicationDidEnterBackground(_ application: UIApplication) {
        // 可选：在进入后台时保持连接或断开连接
        // 根据具体需求决定是否断开连接
    }

    /// Application 进入前台 (iOS)
    public func applicationWillEnterForeground(_ application: UIApplication) {
        // 可选：重新连接（如果之前断开了）
        reconnectIfNeeded()
    }
#endif

    // MARK: - Network Management

    /// 初始化网络
    private func initializeNetwork() {
        initLock.lock()
        defer { initLock.unlock() }

        guard !isInitialized else {
            log("⚠️ 网络已经初始化，跳过重复初始化")
            return
        }

        guard let config = networkConfig else {
            log("⚠️ 未配置网络参数，跳过网络初始化")
            log("💡 请在应用启动前调用 configure() 方法设置网络配置")
            return
        }

        log("🚀 开始初始化 AEAI 网络...")

        // 配置网络管理器
        networkManager.configure(config: config)

        // 创建发送队列
        sendQueue = AENetworkSendQueue(networkManager: networkManager)

        // 注册推送消息回调
        networkManager.registerPushMessageCallback(for: "*") { [weak self] message in
            self?.handleReceivedMessage(message)
        }

        // 连接到服务器
        networkManager.connect { [weak self] success, error in
            if success {
                self?.log("✅ AEAI 网络初始化成功")
                self?.isInitialized = true
            } else {
                self?.log("❌ AEAI 网络初始化失败: \(error?.localizedDescription ?? "未知错误")")
            }
        }
    }

    /// 关闭网络
    private func shutdownNetwork() {
        initLock.lock()
        defer { initLock.unlock() }

        guard isInitialized else { return }

        log("🛑 关闭 AEAI 网络连接...")
        networkManager.disconnect()
        isInitialized = false
        log("✅ AEAI 网络已关闭")
    }

    /// 重新连接（如果需要）
    private func reconnectIfNeeded() {
        initLock.lock()
        let needsReconnect = isInitialized && !networkManager.isConnected
        initLock.unlock()

        if needsReconnect {
            log("🔄 重新连接 AEAI 网络...")
            networkManager.connect { [weak self] success, error in
                if success {
                    self?.log("✅ AEAI 网络重连成功")
                } else {
                    self?.log("❌ AEAI 网络重连失败: \(error?.localizedDescription ?? "未知错误")")
                }
            }
        }
    }

    // MARK: - Public Methods

    /// 手动连接网络（用于需要延迟连接的场景）
    public func connect(completion: ((Bool, Error?) -> Void)? = nil) {
        guard let config = networkConfig else {
            let error = NSError(
                domain: "AEAINetworkModule",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "未配置网络参数"]
            )
            completion?(false, error)
            return
        }

        if !isInitialized {
            networkManager.configure(config: config)
        }

        networkManager.connect(completion: completion)
    }

    /// 手动断开网络
    public func disconnect() {
        networkManager.disconnect()
    }

    /// 获取网络连接状态
    public var isConnected: Bool {
        return networkManager.isConnected
    }

    /// 获取网络管理器实例（供外部使用）
    public var manager: AEUDPNetworkManager {
        return networkManager
    }

    // MARK: - Send Methods

    /// 发送数据（同步，等待发送完成）
    /// - Parameter data: 要发送的数据字典
    /// - Returns: 发送结果
    @discardableResult
    public func send(data: [String: Any]) -> AENetworkSendResult {
        guard let sendQueue = sendQueue else {
            return .failure(NSError(
                domain: "AEAINetworkModule",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "网络未初始化"]
            ))
        }

        return sendQueue.send(data: data)
    }

    /// 异步发送数据
    /// - Parameters:
    ///   - data: 要发送的数据字典
    ///   - completion: 完成回调（可选）
    public func sendAsync(data: [String: Any], completion: ((AENetworkSendResult) -> Void)? = nil) {
        guard let sendQueue = sendQueue else {
            let error = NSError(
                domain: "AEAINetworkModule",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "网络未初始化"]
            )
            completion?(.failure(error))
            return
        }

        sendQueue.sendAsync(data: data, completion: completion)
    }

    // MARK: - Listener Management

    /// 注册消息监听者
    /// - Parameter listener: 监听者实例
    public func addListener(_ listener: AENetworkMessageListener) {
        listenerManager.addListener(listener)
    }

    /// 移除消息监听者
    /// - Parameter listener: 监听者实例
    public func removeListener(_ listener: AENetworkMessageListener) {
        listenerManager.removeListener(listener)
    }

    /// 移除所有监听者
    public func removeAllListeners() {
        listenerManager.removeAllListeners()
    }

    /// 获取监听者数量
    public var listenerCount: Int {
        return listenerManager.count
    }

    // MARK: - Private Methods

    /// 处理接收到的消息
    private func handleReceivedMessage(_ message: [String: Any]) {
        log("📨 收到消息: \(message["type"] ?? "unknown")")

        // 通知所有监听者
        listenerManager.notifyListeners(message: message)
    }

    // MARK: - Utilities

    /// 日志输出
    private func log(_ message: String) {
        print("[AEAINetworkModule] \(message)")
    }
}
