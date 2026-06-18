import SwiftUI
import AppKit

// MARK: - Contact Card View

/// 联系人卡片预览视图，显示检测到的联系人信息并提供合并选项
struct ContactCardView: View {
    @ObservedObject var detectionService = ContactDetectionService.shared
    @State private var isExpanded = false
    
    var body: some View {
        VStack(spacing: 0) {
            if detectionService.showContactPrompt, let contact = detectionService.detectedContact {
                // 联系人卡片预览
                VStack(alignment: .leading, spacing: 12) {
                    // 标题栏
                    HStack {
                        Image(systemName: "person.circle.fill")
                            .foregroundColor(.blue)
                            .font(.system(size: 18))
                        
                        Text("检测到联系信息")
                            .font(.system(size: 14, weight: .semibold))
                        
                        Spacer()
                        
                        // 操作按钮
                        HStack(spacing: 8) {
                            Button(action: {
                                withAnimation {
                                    detectionService.ignoreContact()
                                }
                            }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                                    .font(.system(size: 14))
                            }
                            .buttonStyle(.plain)
                            .help("忽略")
                            
                            Button(action: {
                                withAnimation {
                                    isExpanded.toggle()
                                }
                            }) {
                                Image(systemName: isExpanded ? "chevron.up.circle.fill" : "chevron.down.circle.fill")
                                    .foregroundColor(.blue)
                                    .font(.system(size: 14))
                            }
                            .buttonStyle(.plain)
                            .help(isExpanded ? "收起详情" : "展开详情")
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    
                    // 联系人摘要
                    VStack(alignment: .leading, spacing: 8) {
                        if let name = contact.name {
                            HStack {
                                Image(systemName: "person.fill")
                                    .foregroundColor(.secondary)
                                    .font(.system(size: 12))
                                Text(name)
                                    .font(.system(size: 16, weight: .medium))
                            }
                        }
                        
                        if let phone = contact.phone {
                            HStack {
                                Image(systemName: "phone.fill")
                                    .foregroundColor(.secondary)
                                    .font(.system(size: 12))
                                Text(phone)
                                    .font(.system(size: 14))
                            }
                        }
                        
                        if isExpanded {
                            Divider()
                                .padding(.vertical, 4)
                            
                            // 详细联系人信息
                            if let address = contact.address {
                                HStack(alignment: .top) {
                                    Image(systemName: "mappin.circle.fill")
                                        .foregroundColor(.secondary)
                                        .font(.system(size: 12))
                                    Text(address)
                                        .font(.system(size: 13))
                                        .lineLimit(2)
                                }
                            }
                            
                            if let email = contact.email {
                                HStack {
                                    Image(systemName: "envelope.fill")
                                        .foregroundColor(.secondary)
                                        .font(.system(size: 12))
                                    Text(email)
                                        .font(.system(size: 13))
                                }
                            }
                            
                            if let company = contact.company {
                                HStack {
                                    Image(systemName: "building.2.fill")
                                        .foregroundColor(.secondary)
                                        .font(.system(size: 12))
                                    Text(company)
                                        .font(.system(size: 13))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    
                    // 操作按钮栏
                    HStack(spacing: 12) {
                        Button(action: {
                            withAnimation {
                                detectionService.cancelCreateContact()
                            }
                        }) {
                            Text("取消")
                                .font(.system(size: 13, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(Color(NSColor.controlBackgroundColor))
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        
                        Button(action: {
                            withAnimation {
                                detectionService.confirmCreateContact()
                            }
                        }) {
                            Text("创建联系人")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(Color.blue)
                                .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                }
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(NSColor.controlBackgroundColor))
                        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 2)
                )
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: detectionService.showContactPrompt)
        .animation(.easeInOut(duration: 0.2), value: isExpanded)
    }
}

// MARK: - Contact Card Preview

/// 独立的联系人卡片预览，可在面板中显示
struct ContactCardPreview: View {
    let contact: ContactInfo
    @State private var isHovered = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 卡片头部
            HStack {
                Image(systemName: "person.crop.circle.fill")
                    .foregroundColor(.blue)
                    .font(.system(size: 24))
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(contact.displayTitle)
                        .font(.system(size: 16, weight: .semibold))
                    
                    if !contact.displaySubtitle.isEmpty {
                        Text(contact.displaySubtitle)
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                
                Spacer()
                
                Image(systemName: "person.badge.plus")
                    .foregroundColor(.blue)
                    .font(.system(size: 18))
            }
            
            Divider()
            
            // 联系人详情
            VStack(alignment: .leading, spacing: 8) {
                if let phone = contact.phone {
                    contactDetailRow(icon: "phone.fill", text: phone)
                }
                
                if let address = contact.address {
                    contactDetailRow(icon: "mappin.circle.fill", text: address)
                }
                
                if let email = contact.email {
                    contactDetailRow(icon: "envelope.fill", text: email)
                }
                
                if let company = contact.company {
                    contactDetailRow(icon: "building.2.fill", text: company)
                }
            }
            
            // 来源信息
            if !contact.sourceItems.isEmpty {
                Divider()
                
                HStack {
                    Image(systemName: "doc.on.doc.fill")
                        .foregroundColor(.secondary)
                        .font(.system(size: 11))
                    
                    Text("来自 \(contact.sourceItems.count) 个妙贴灵动板条目")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    
                    Spacer()
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(NSColor.controlBackgroundColor))
                .shadow(color: isHovered ? .black.opacity(0.15) : .black.opacity(0.05),
                       radius: isHovered ? 12 : 6,
                       x: 0, y: isHovered ? 4 : 2)
        )
        .scaleEffect(isHovered ? 1.02 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }
    
    private func contactDetailRow(icon: String, text: String) -> some View {
        HStack(alignment: .top) {
            Image(systemName: icon)
                .foregroundColor(.secondary)
                .font(.system(size: 12))
                .frame(width: 16)
            
            Text(text)
                .font(.system(size: 14))
                .lineLimit(2)
            
            Spacer()
        }
    }
}

// MARK: - Preview Provider

#if DEBUG
struct ContactCardView_Previews: PreviewProvider {
    static var previews: some View {
        let contact = ContactInfo(
            name: "张三",
            phone: "138-1234-5678",
            address: "北京市朝阳区建国门外大街1号",
            email: "zhangsan@example.com",
            company: "科技有限公司",
            sourceItems: [UUID(), UUID()]
        )
        
        VStack {
            ContactCardPreview(contact: contact)
                .frame(width: 280)
                .padding()
            
            ContactCardView()
                .frame(width: 300)
                .padding()
        }
        .frame(width: 400, height: 600)
    }
}
#endif