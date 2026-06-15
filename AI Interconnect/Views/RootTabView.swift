//
//  RootTabView.swift
//  AI Interconnect
//

import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            ChatView()
                .tabItem { Label("Chat", systemImage: "bubble.left.and.text.bubble.right") }
            HubView()
                .tabItem { Label("Hub", systemImage: "house") }
            TopologyView()
                .tabItem { Label("Topology", systemImage: "point.3.connected.trianglepath.dotted") }
            LineageView()
                .tabItem { Label("Lineage", systemImage: "books.vertical") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}
