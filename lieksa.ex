
defmodule Lieksa do
  def read_file(f) do
    case File.read(f) do
      {:ok, contents} ->
        contents
      {:error, :enoent} ->
        IO.puts "The given file: #{file} does not exist in this context."
        System.halt()
      {:error, reason} ->
        IO.puts "Something went wrong while trying to read #{file}: #{reason}"
        System.halt()
    end
  end

  # Write d to f, where d is a string and f is a file.
  def write_out(d, f) do
    case File.write(f, d, [:append]) do
      :ok ->
        true
      {:error, reason} ->
        IO.puts "Failed to write to #{file}. Reason: #{reason}"
    end
  end

  # Return a string instead of nil so everything else like the file writing works fine
  def generate_html(nil, _buffer), do: ""

  def generate_html(%{"name" => function_name, "arguments" => arguments}, buffer) do
    arguments_text = case arguments do
      "" -> "Receives no arguments"
      _  -> "Receives: #{arguments}"
    end

    """
    <h2 class="lieksa-function-name" id="#{function_name}">#{function_name}</h2>

    <h3 class="lieksa-function-arguments">#{arguments_text}</h3>

    <p class="lieksa-function-description">
    #{buffer}
    </p>
    """
  end

  def generate_nav(functions) do
    links = Enum.map(functions, fn
      nil  -> ""
      name -> "    <li><a href='##{name}'>#{name}</a></li>"
    end)

    nav_opening = """
    <button id="lieksa-toggle-nav">Toggle directory display</button>

    <nav id="lieksa-nav" style="display: none">
      <ol>
    """

    nav_closing = """
      </ol>
    </nav>

    <script>
      // if you don't like reading this, then consider French Press CoffeeScript!
      // https://github.com/chomp-it/Kahvi

      const toggleButton = document.getElementById('lieksa-toggle-nav');
      const navElement   = document.getElementById('lieksa-nav');

      toggleButton.addEventListener("click", () => {
        if (navElement.style.display === 'block') {
          navElement.style.display = 'none';
        } else {
          navElement.style.display = 'block';
        }
      });
    </script>
    """

    [nav_opening] ++ links ++ [nav_closing]
    |> Enum.filter(&(&1 != "")) # filter out blank strings -- ""
    |> Enum.join("\n")
  end

  def add_nav(ls, file_to_create) do
    Enum.reduce(ls, [], fn l, acc ->
      cond do
        String.starts_with?(line, "def") ->
          case Regex.named_captures(~r/def (?<name>.*?)\((?<arguments>.*?)\)/, line) do
            %{"name" => name} -> acc ++ [name]
            nil               -> acc
          end
        String.contains?(line, ["->", "=>"]) ->
          case Regex.named_captures(~r/(?<name>.*) = (?<arguments>\(.*\) )?(->|=>)/, line) do
            %{"name" => name} -> acc ++ [name]
            nil               -> acc
          end
        true -> accumulator
      end
    end)
    |> generate_nav()
    |> write_out(file_to_create)
  end

  # returns true if any Lieksa was detected in a given file
  def html_was_generated(f) do
    ls = read_file(f)
    |> String.split("\n")

    Enum.any?(ls, fn l ->
      String.contains?(l, "class=\"lieksa-function-name\"")
    end)
  end
end

# TODO: make this smaller
def main([fileToRead, fileToCreate | flags]) do
  # generate a stylesheet and link it to the HTML file
  link_element = case Enum.member?(flags, "style-it") do
    true ->
      """
      body {
        font-family: -apple-system, BlinkMacSystemFont, sans-serif;
      }

      h2 {
      color: #32738C;
      }
      """ |> Lieksa.write_out("lieksa.css")

      "<link rel='stylesheet' href='lieksa.css'>"
    false ->
      ""
  end

  """
  <!DOCTYPE html>
  <html>
  <head>
    <meta charset="utf-8">
    <title>Lieksa Documentation</title>
    #{link_element}
  </head>
  <body>

  <!--Generated with Lieksa-->

  """ |> Lieksa.write_out(fileToCreate)

  lines = Lieksa.read_file(fileToRead)
  |> String.split("\n")

  # add a <nav> element to the HTML file with links
  if Enum.member?(flags, "create-nav") do
    Lieksa.add_nav(lines, fileToCreate)
  end

  Enum.reduce(lines, [], fn line, accumulator ->
    cond do
      # comments get added to the buffer
      String.starts_with?(line, ["#", "//"]) ->
        accumulator ++ [line]

      String.starts_with?(line, ["def", "function"]) ->
        groups = Regex.named_captures(~r/(def|function) (?<name>.*?)\((?<arguments>.*?)\)/, line)

        cleaned_buffer = accumulator
        |> Enum.map(&String.replace_prefix(&1, "# ", "")) # remove the comment hashtags
        |> Enum.map(&String.replace_prefix(&1, "// ", ""))
        |> Enum.join("<br>\n") # add HTML newlines and normal newlines

        Lieksa.generate_html(groups, cleaned_buffer)
        |> Lieksa.write_out(fileToCreate)

        []
      String.match?(line, ~r/(.*) = (\(.*\) )?(->|=>)/) -> # handle CoffeeScript/JS arrow functions
        # I know this is repetitive
        groups = Regex.named_captures(~r/(?<name>.*) = (?<arguments>\(.*\) )?(->|=>)/, line)

        cleaned_buffer = accumulator
        |> Enum.map(&String.replace_prefix(&1, "# ", "")) # remove the comment hashtags
        |> Enum.map(&String.replace_prefix(&1, "// ", ""))
        |> Enum.join("<br>\n") # add HTML newlines and normal newlines

        Lieksa.generate_html(groups, cleaned_buffer)
        |> Lieksa.write_out(fileToCreate)

        []
      true ->
        accumulator
    end
  end)

  # close the opened HTML tags
  """
  </body>
  </html>
  """ |> Lieksa.write_out(fileToCreate)

  if Lieksa.html_was_generated(fileToCreate) do
    IO.puts "Successfully generated your HTML in #{fileToCreate}. Cheers!"
  else
    IO.puts "Lieksa didn't find any functions to generate in #{fileToRead}"
    System.halt()
  end
end

def main(_args) do
  IO.puts "Please provide your code and your desired output file name as the first and second arguments."
  System.halt() # This may not be necessary
end

main(System.argv())
