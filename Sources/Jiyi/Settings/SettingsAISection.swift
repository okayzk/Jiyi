// Modified by Targo contributors.
import SwiftUI

/// The AI service's configuration on the Translation pane, folded by
/// default: the endpoint, models, timeout and test, AI-only output options,
/// and the two prompts, which open in a sheet.
struct SettingsAISection: View {
    @EnvironmentObject private var services: SettingsServices
    @Binding var draft: AppConfiguration
    var save: () -> Void
    var debouncedSave: () -> Void

    private enum Prompt: Identifiable {
        case system
        case explanation
        var id: Self { self }
    }

    @State private var expanded = false
    @State private var aiHealth: ProviderHealth = .unknown
    @State private var editingPrompt: Prompt?

    var body: some View {
        SettingsSection {
            disclosureRow
            if expanded {
                SettingsRowDivider()
                SettingsTextRow(
                    title: "Base URL",
                    text: $draft.baseURL,
                    placeholder: "http://localhost:11434/v1",
                    id: "settings.ai.baseURL",
                    onChange: debouncedSave
                )
                SettingsRowDivider()
                SettingsSecureRow(
                    title: "API Key",
                    text: $draft.apiKey,
                    placeholder: L.pick("Optional, stored on this Mac", "可留空，仅保存在本机"),
                    id: "settings.ai.apiKey",
                    onChange: debouncedSave
                )
                SettingsRowDivider()
                SettingsTextRow(
                    title: L.pick("Translation Model", "翻译模型"),
                    text: $draft.textModel,
                    placeholder: "text model",
                    id: "settings.ai.textModel",
                    onChange: debouncedSave
                )
                SettingsRowDivider()
                modelKindRow
                SettingsRowDivider()
                SettingsTextRow(
                    title: L.pick("Screenshot Model", "截图模型"),
                    text: $draft.screenshotModel,
                    placeholder: "vision model",
                    id: "settings.ai.screenshotModel",
                    onChange: debouncedSave
                )
                SettingsRowDivider()
                timeoutRow
                SettingsRowDivider()
                testRow
                SettingsRowDivider()
                SettingsToggleRow(
                    title: L.pick("Phonetic", "音标"),
                    id: "settings.ai.phonetic",
                    isOn: $draft.phoneticEnabled,
                    onChange: save
                )
                .opacity(generalOnly)
                .disabled(isTranslationOnly)
                SettingsRowDivider()
                SettingsToggleRow(
                    title: L.pick("Smart Explanation", "智能注释"),
                    id: "settings.ai.smartExplanation",
                    isOn: $draft.smartExplanationEnabled,
                    onChange: save
                )
                .opacity(generalOnly)
                .disabled(isTranslationOnly)
                SettingsRowDivider()
                SettingsToggleRow(
                    title: L.pick("Expand Explanation by Default", "注释默认展开"),
                    id: "settings.ai.expandExplanation",
                    isOn: $draft.smartExplanationExpandedByDefault,
                    onChange: save
                )
                .opacity(draft.smartExplanationEnabled && !isTranslationOnly ? 1 : SettingsStyle.disabledOpacity)
                .disabled(!draft.smartExplanationEnabled || isTranslationOnly)
                SettingsRowDivider()
                // Screenshot AI still uses the system prompt, so it stays editable.
                promptRow(.system)
                SettingsRowDivider()
                promptRow(.explanation)
                    .opacity(generalOnly)
                    .disabled(isTranslationOnly)
            }
        }
        .sheet(item: $editingPrompt) { prompt in
            PromptEditorSheet(
                title: title(prompt),
                note: note(prompt),
                defaultText: defaultText(prompt),
                initialText: text(prompt).wrappedValue
            ) { newText in
                text(prompt).wrappedValue = newText
                save()
            }
        }
    }

    private var disclosureRow: some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
                expanded.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.pick("AI Settings", "AI 设置"))
                        .font(SettingsStyle.rowTitleFont)
                    Text(summary)
                        .font(SettingsStyle.rowSubtitleFont)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(expanded ? 90 : 0))
            }
            .padding(.vertical, SettingsStyle.rowVerticalPadding)
            .frame(minHeight: SettingsStyle.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L.pick("AI Settings", "AI 设置"))
        .accessibilityValue(expanded ? L.pick("Expanded", "已展开") : L.pick("Collapsed", "已收起"))
        .accessibilityIdentifier("settings.ai.disclosure")
    }

    /// Tells a general LLM from a translation-only model; the subtitle says
    /// what the choice changes.
    private var modelKindRow: some View {
        SettingsRow(
            title: L.pick("Model Type", "模型类型"),
            subtitle: isTranslationOnly
                ? L.pick("Translation only, e.g. Index-Translate", "只返回译文，如 Index-Translate")
                : L.pick("With phonetics and explanations, e.g. GPT", "支持音标和注释，如 GPT"),
            id: "settings.ai.modelKind"
        ) {
            Picker(L.pick("Model Type", "模型类型"), selection: $draft.aiModelKind) {
                Text(L.pick("General LLM", "通用大模型")).tag(AIModelKind.general)
                Text(L.pick("Translation-Only", "翻译专用模型")).tag(AIModelKind.translationOnly)
            }
            .labelsHidden()
            .frame(width: SettingsStyle.pickerWidth)
            .onChange(of: draft.aiModelKind) { save() }
        }
    }

    private var isTranslationOnly: Bool { draft.aiModelKind == .translationOnly }

    /// Opacity for rows only a general LLM honours.
    private var generalOnly: Double { isTranslationOnly ? SettingsStyle.disabledOpacity : 1 }

    /// Endpoint host and model, so the folded row still says what AI uses.
    private var summary: String {
        let model = draft.textModel.trimmingCharacters(in: .whitespacesAndNewlines)
        let host = URL(string: draft.baseURL)?.host ?? draft.baseURL
        if model.isEmpty {
            return L.pick("Model not set", "尚未设置模型")
        }
        return "\(model) · \(host)"
    }

    /// Only the AI request honours this; the API providers use a fixed 15 s.
    private var timeoutRow: some View {
        SettingsRow(title: L.pick("Timeout", "超时"), id: "settings.ai.timeout") {
            HStack(spacing: 6) {
                TextField(L.pick("Timeout", "超时"), value: $draft.timeoutSeconds, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 60)
                    .onChange(of: draft.timeoutSeconds) { debouncedSave() }
                Text(L.pick("seconds", "秒"))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
    }

    /// Manual probe: AI is never checked automatically because a probe
    /// spends tokens and depends on the fields being edited.
    private var testRow: some View {
        SettingsRow(title: L.pick("Connection", "连接"), id: "settings.ai.test") {
            HStack(spacing: 8) {
                ProviderHealthIndicator(health: aiHealth)
                Button(L.pick("Test", "测试")) {
                    let configuration = draft
                    aiHealth = .checking
                    Task { @MainActor in
                        aiHealth = await services.checkAI(configuration)
                    }
                }
                .disabled(aiHealth == .checking)
            }
        }
    }

    private func promptRow(_ prompt: Prompt) -> some View {
        let isDefault = text(prompt).wrappedValue == defaultText(prompt)
        return SettingsRow(
            title: title(prompt),
            subtitle: isDefault ? L.pick("Default", "默认") : L.pick("Edited", "已修改"),
            id: prompt == .system ? "settings.ai.systemPrompt" : "settings.ai.explanationPrompt"
        ) {
            Button(L.pick("Edit…", "编辑…")) {
                editingPrompt = prompt
            }
        }
    }

    private func title(_ prompt: Prompt) -> String {
        switch prompt {
        case .system: return L.pick("System Prompt", "系统提示词")
        case .explanation: return L.pick("Smart Explanation Prompt", "智能注释提示词")
        }
    }

    private func note(_ prompt: Prompt) -> String {
        switch prompt {
        case .system: return L.pick("Wrap the answer in <\(Branding.namespace)-result>.", "译文需用 <\(Branding.namespace)-result> 包裹。")
        case .explanation: return L.pick("Content goes into <\(Branding.namespace)-desc>.", "内容写入 <\(Branding.namespace)-desc>。")
        }
    }

    private func defaultText(_ prompt: Prompt) -> String {
        switch prompt {
        case .system: return AppConfiguration.defaultConfig.systemPrompt
        case .explanation: return AppConfiguration.defaultConfig.smartExplanationPrompt
        }
    }

    private func text(_ prompt: Prompt) -> Binding<String> {
        switch prompt {
        case .system: return $draft.systemPrompt
        case .explanation: return $draft.smartExplanationPrompt
        }
    }
}
