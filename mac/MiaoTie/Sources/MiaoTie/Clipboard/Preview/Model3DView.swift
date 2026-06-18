import AppKit
import SwiftUI
import SceneKit

// MARK: - 3D Model Preview (SceneKit)

struct Model3DView: NSViewRepresentable {
    let filePath: String

    func makeNSView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = SCNScene()
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = true
        view.backgroundColor = .clear
        view.showsStatistics = false
        view.antialiasingMode = .multisampling4X

        // Load the 3D model
        let url = URL(fileURLWithPath: filePath)
        if let scene = try? SCNScene(url: url, options: nil) {
            view.scene = scene

            // Center and fit the camera to the model
            if let node = scene.rootNode.childNodes.first {
                let (minVec, maxVec) = node.boundingBox
                let sizeX = maxVec.x - minVec.x
                let sizeY = maxVec.y - minVec.y
                let sizeZ = maxVec.z - minVec.z
                let centerX = (minVec.x + maxVec.x) / 2
                let centerY = (minVec.y + maxVec.y) / 2
                let centerZ = (minVec.z + maxVec.z) / 2
                node.position = SCNVector3(
                    node.position.x - centerX,
                    node.position.y - centerY,
                    node.position.z - centerZ
                )

                // Set up camera to fit the model
                let cameraNode = SCNNode()
                cameraNode.camera = SCNCamera()
                let maxDim = max(sizeX, sizeY, sizeZ)
                let fovRad: CGFloat = 60.0 * .pi / 180.0
                let halfFov = fovRad / 2.0
                let cameraDistance = maxDim / (2.0 * tan(halfFov)) * 1.5
                let camY = maxDim * 0.3
                cameraNode.position = SCNVector3(0, camY, cameraDistance)
                cameraNode.look(at: SCNVector3(0, 0, 0))
                scene.rootNode.addChildNode(cameraNode)
            }
        } else {
            // Fallback: show error indicator
            let text = SCNText(string: "无法加载模型", extrusionDepth: 0.5)
            text.font = NSFont.systemFont(ofSize: 2)
            text.flatness = 0.1
            let textNode = SCNNode(geometry: text)
            textNode.position = SCNVector3(-3, 0, 0)
            view.scene?.rootNode.addChildNode(textNode)
        }

        return view
    }

    func updateNSView(_ nsView: SCNView, context: Context) {}
}
