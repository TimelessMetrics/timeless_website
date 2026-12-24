defmodule TimelessWebsite.Docs do
  @moduledoc """
  Loads the markdown guides in `priv/docs`. Each file starts with a simple
  front-matter block:

      ---
      title: ...
      description: ...
      section: ...
      order: 10
      repo: ...
      docs_url: ...
      ---

  A `{{cast:id}}` line in a guide is replaced with an asciinema player
  element wired to `/casts/<id>.cast`.
  """

  alias TimelessWebsite.Casts

  defmodule Doc do
    @enforce_keys [:slug, :title, :description, :section, :order, :body_md, :body_html]
    defstruct [
      :slug,
      :title,
      :description,
      :section,
      :order,
      :body_md,
      :body_html,
      :repo,
      :docs_url,
      :read_minutes,
      casts: []
    ]
  end

  @sections [
    {"Start Here", 10},
    {"SQLite & libSQL", 20},
    {"Phoenix Suite", 30},
    {"Accounting", 40},
    {"Reference", 50}
  ]

  def sections, do: Enum.map(@sections, &elem(&1, 0))

  def all do
    docs_dir()
    |> Path.join("*.md")
    |> Path.wildcard()
    |> Enum.map(&load/1)
    |> Enum.sort_by(&{section_rank(&1.section), &1.order, &1.title})
  end

  def get(slug) when is_binary(slug) do
    Enum.find(all(), &(&1.slug == slug))
  end

  def get!(slug) do
    get(slug) || raise ArgumentError, "unknown doc: #{slug}"
  end

  def grouped do
    docs = all()

    for section <- sections() do
      items = Enum.filter(docs, &(&1.section == section))
      if items != [], do: {section, items}
    end
  end

  def neighbours(slug) do
    docs = all()
    index = Enum.find_index(docs, &(&1.slug == slug))

    if index do
      prev = if index > 0, do: Enum.at(docs, index - 1)
      next = Enum.at(docs, index + 1)
      {prev, next}
    else
      {nil, nil}
    end
  end

  defp docs_dir do
    Application.app_dir(:timeless_website, "priv/docs")
  end

  defp section_rank(section) do
    case List.keyfind(@sections, section, 0) do
      {_, rank} -> rank
      nil -> 99
    end
  end

  defp load(path) do
    raw = File.read!(path)
    {meta, body} = split_front_matter(raw)
    slug = Path.basename(path, ".md")

    cast_ids =
      Regex.scan(~r/^\{\{cast:([a-z0-9\-]+)\}\}\s*$/m, body)
      |> Enum.map(&List.last/1)

    %Doc{
      slug: slug,
      title: meta["title"] || slug,
      description: meta["description"] || "",
      section: meta["section"] || "Reference",
      order: parse_int(meta["order"]),
      repo: meta["repo"],
      docs_url: meta["docs_url"],
      body_md: body,
      body_html: render_markdown(body),
      casts: cast_ids,
      read_minutes: read_minutes(body)
    }
  end

  defp split_front_matter(raw) do
    case Regex.run(~r/\A---\s*\n(.*?)\n---\s*\n(.*)\z/s, raw) do
      [_, front, body] ->
        meta =
          front
          |> String.split("\n", trim: true)
          |> Map.new(fn line ->
            [key, value] = String.split(line, ":", parts: 2)
            {String.trim(key), String.trim(value)}
          end)

        {meta, body}

      _ ->
        {%{}, raw}
    end
  end

  defp parse_int(nil), do: 999

  defp parse_int(value) do
    case Integer.parse(String.trim(value)) do
      {n, _} -> n
      :error -> 999
    end
  end

  defp read_minutes(body) do
    words = body |> String.split(~r/\s+/, trim: true) |> length()
    max(1, div(words, 220))
  end

  defp render_markdown(markdown) do
    markdown
    |> strip_leading_h1()
    |> replace_casts()
    |> MDEx.to_html!(
      extension: [
        table: true,
        autolink: true,
        strikethrough: true,
        tasklist: true,
        footnotes: true
      ],
      render: [unsafe: true],
      sanitize: false
    )
  end

  defp strip_leading_h1(markdown) do
    Regex.replace(~r/\A\s*# [^\n]+\n+/, markdown, "")
  end

  defp replace_casts(markdown) do
    Regex.replace(~r/^\{\{cast:([a-z0-9\-]+)\}\}\s*$/m, markdown, fn _, id ->
      cast = Casts.get(id)
      title = if cast, do: cast.title, else: id

      """
      <figure class="cast-figure">
        <figcaption>
          <span class="cast-label">asciinema</span>
          <span class="cast-title">#{escape(title)}</span>
        </figcaption>
        <div class="cast-player" data-cast="/casts/#{id}.cast"></div>
      </figure>
      """
    end)
  end

  defp escape(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
  end
end
