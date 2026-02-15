import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var assetStore: AssetStore
    @Query(sort: \Book.updatedAt, order: .reverse) private var books: [Book]

    @State private var isShowingNewBook = false
    @State private var newBookTitle = ""

    var body: some View {
        VStack(spacing: 0) {
            if books.isEmpty {
                EmptyStateView()
            } else {
                ScrollView {
                    LazyVStack(spacing: 16) {
                        ForEach(books) { book in
                            NavigationLink {
                                BookDetailView(book: book)
                            } label: {
                                BookRowView(book: book, assetStore: assetStore)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                }
            }
        }
        .navigationTitle("Memento")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    newBookTitle = ""
                    isShowingNewBook = true
                } label: {
                    Label("New Book", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isShowingNewBook) {
            NewBookSheet(title: $newBookTitle) {
                let book = Book(title: newBookTitle.isEmpty ? "Untitled Book" : newBookTitle)
                modelContext.insert(book)
            }
            .presentationDetents([.medium])
        }
    }
}

private struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "books.vertical")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(.tint)
            Text("Start your first Book")
                .font(.title2.weight(.semibold))
            Text("Create a Book to collect pages and memories.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

private struct BookRowView: View {
    let book: Book
    let assetStore: AssetStore

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(.secondarySystemBackground))
                    .frame(width: 88, height: 112)
                if let coverId = book.coverAssetId,
                   let image = assetStore.thumbnailImage(for: coverId) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 88, height: 112)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(book.title)
                    .font(.headline)
                Text("\(book.pages.count) pages")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
        }
        .padding(16)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 4)
    }
}

private struct NewBookSheet: View {
    @Binding var title: String
    let onCreate: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                TextField("Book title", text: $title)
                    .textFieldStyle(.roundedBorder)
                Text("You can change this later.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding()
            .navigationTitle("New Book")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Create") {
                        onCreate()
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
