module Notes
  class ToggleTask
    TASK_LINE = /\A(\s*)(?:[-*+]|\d+\.)\s+\[( |x|X)\]\s/

    def initialize(note:, index:)
      @note  = note
      @index = Integer(index)
    end

    def call
      raise ArgumentError, "negative index" if @index.negative?

      lines = @note.body.to_s.split("\n", -1)
      count = -1
      mutated = false

      lines.each_with_index do |line, line_idx|
        match = TASK_LINE.match(line)
        next unless match

        count += 1
        next unless count == @index

        marker_pos = line.index(/\[( |x|X)\]/)
        current = line[marker_pos + 1]
        replacement = current == " " ? "x" : " "
        lines[line_idx] = line.dup.tap { |s| s[marker_pos + 1] = replacement }
        mutated = true
        break
      end

      raise ArgumentError, "index out of range" unless mutated

      @note.update!(body: lines.join("\n"))
      @note
    end
  end
end
