# frozen_string_literal: true

RSpec.describe OmniAI::Google::Chat do
  let(:client) { OmniAI::Google::Client.new }

  describe "DEFAULT_MODEL" do
    it "is gemini-3.8-flash" do
      expect(described_class::DEFAULT_MODEL).to eq("gemini-3.8-flash")
    end

    it "tracks the GEMINI_FLASH alias" do
      expect(described_class::DEFAULT_MODEL).to eq(described_class::Model::GEMINI_FLASH)
    end
  end

  describe "Model" do
    it "has GEMINI_4_ARGON" do
      expect(described_class::Model::GEMINI_4_ARGON).to eq("gemini-4-argon")
    end

    it "has GEMINI_4_CARBON" do
      expect(described_class::Model::GEMINI_4_CARBON).to eq("gemini-4-carbon")
    end

    it "has GEMINI_4_HYDROGEN" do
      expect(described_class::Model::GEMINI_4_HYDROGEN).to eq("gemini-4-hydrogen")
    end

    it "has GEMINI_4_NEON" do
      expect(described_class::Model::GEMINI_4_NEON).to eq("gemini-4-neon")
    end

    it "has GEMINI_HELIUM" do
      expect(described_class::Model::GEMINI_HELIUM).to eq("gemini-helium")
    end

    it "keeps GEMINI_FLASH on gemini-3.8-flash" do
      expect(described_class::Model::GEMINI_FLASH).to eq("gemini-3.8-flash")
    end

    it "keeps GEMINI_PRO on gemini-3.1-pro-preview" do
      expect(described_class::Model::GEMINI_PRO).to eq("gemini-3.1-pro-preview")
    end
  end

  describe ".process!" do
    subject(:completion) { described_class.process!(prompt, client:, model:) }

    let(:model) { described_class::Model::GEMINI_PRO }

    context "with a string prompt" do
      let(:prompt) { "Tell me a joke!" }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            contents: [
              { role: "user", parts: [{ text: "Tell me a joke!" }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "Two elephants fall off a cliff. Boom! Boom!" }],
              },
              finishReason: "STOP",
            }],
          })
      end

      it { expect(completion.text).to eql("Two elephants fall off a cliff. Boom! Boom!") }
      it { expect(completion.finish_reason.reason).to eq(:stop) }
    end

    context "with an array prompt" do
      let(:prompt) do
        OmniAI::Chat::Prompt.build do |prompt|
          prompt.system("You are an expert in geography.")
          prompt.user("What is the capital of Canada?")
        end
      end

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            system_instruction: {
              role: "system",
              parts: [{ text: "You are an expert in geography." }],
            },
            contents: [{
              role: "user",
              parts: [{ text: "What is the capital of Canada?" }],
            }],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "The capital of Canada is Ottawa." }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("The capital of Canada is Ottawa.") }
    end

    context "with a temperature" do
      subject(:completion) { described_class.process!(prompt, client:, model:, temperature:) }

      let(:prompt) { "Pick a number between 1 and 5." }
      let(:temperature) { 2.0 }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { temperature: },
            contents: [
              { role: "user", parts: [{ text: prompt }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "3" }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("3") }
    end

    context "when streaming" do
      subject(:completion) { described_class.process!(prompt, client:, model:, stream:) }

      let(:prompt) { "Tell me a story." }
      let(:stream) { proc { |chunk| chunks << chunk } }
      let(:chunks) { [] }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:streamGenerateContent?alt=sse&key=...")
          .with(body: {
            contents: [
              { role: "user", parts: [{ text: prompt }] },
            ],
          })
          .to_return(body: <<~STREAM)
            data: #{JSON.generate(candidates: [{ content: { parts: [{ text: 'Hello' }], role: 'model' }, index: 0 }])}\n
            data: #{JSON.generate(candidates: [{ content: { parts: [{ text: ' ' }], role: 'model' }, index: 0 }])}\n
            data: #{JSON.generate(candidates: [{ content: { parts: [{ text: 'World' }], role: 'model' }, index: 0 }])}\n
            data: #{JSON.generate(candidates: [{ finishReason: 'STOP', index: 0 }])}\n
          STREAM
      end

      it { expect(completion.text).to eql("Hello World") }
      it { expect(completion.finish_reason.reason).to eq(:stop) }
    end

    context "when formatting as JSON" do
      subject(:completion) { described_class.process!(prompt, client:, model:, format: :json) }

      let(:prompt) do
        OmniAI::Chat::Prompt.build do |prompt|
          prompt.user("What is the name of the dummer for the Beatles?")
        end
      end

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=sse&key=...")
          .with(body: {
            generationConfig: { responseMimeType: "application/json" },
            contents: [
              {
                role: "user",
                parts: [{ text: "What is the name of the dummer for the Beatles?" }],
              },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              index: 0,
              content: {
                role: "assistant",
                parts: [{ text: '{ "name": "Ringo" }' }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql('{ "name": "Ringo" }') }
    end

    context "with a max_tokens option" do
      subject(:completion) { described_class.process!(prompt, client:, model:, max_tokens: 512) }

      let(:prompt) { "Pick a number between 1 and 5." }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { maxOutputTokens: 512 },
            contents: [
              { role: "user", parts: [{ text: prompt }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{ content: { role: "assistant", parts: [{ text: "3" }] } }],
          })
      end

      it { expect(completion.text).to eql("3") }
    end

    context "with a max_tokens configured globally" do
      subject(:completion) { described_class.process!(prompt, client:, model:) }

      let(:prompt) { "Pick a number between 1 and 5." }

      around do |example|
        OmniAI::Google.config.chat_options[:max_tokens] = 1024
        example.run
      ensure
        OmniAI::Google.config.chat_options.delete(:max_tokens)
      end

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { maxOutputTokens: 1024 },
            contents: [
              { role: "user", parts: [{ text: prompt }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{ content: { role: "assistant", parts: [{ text: "3" }] } }],
          })
      end

      it { expect(completion.text).to eql("3") }
    end

    context "with a max_tokens option overriding the configured value" do
      subject(:completion) { described_class.process!(prompt, client:, model:, max_tokens: 512) }

      let(:prompt) { "Pick a number between 1 and 5." }

      around do |example|
        OmniAI::Google.config.chat_options[:max_tokens] = 1024
        example.run
      ensure
        OmniAI::Google.config.chat_options.delete(:max_tokens)
      end

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { maxOutputTokens: 512 },
            contents: [
              { role: "user", parts: [{ text: prompt }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{ content: { role: "assistant", parts: [{ text: "3" }] } }],
          })
      end

      it { expect(completion.text).to eql("3") }
    end

    context "with thinking: true option" do
      subject(:completion) { described_class.process!(prompt, client:, model:, thinking: true) }

      let(:prompt) { "Tell me a joke!" }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { thinkingConfig: { includeThoughts: true } },
            contents: [
              { role: "user", parts: [{ text: "Tell me a joke!" }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "Two elephants fall off a cliff. Boom! Boom!" }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("Two elephants fall off a cliff. Boom! Boom!") }
    end

    context "with thinking: { thinkingBudget: 1024 } option" do
      subject(:completion) { described_class.process!(prompt, client:, model:, thinking: { thinkingBudget: 1024 }) }

      let(:prompt) { "Tell me a joke!" }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { thinkingConfig: { includeThoughts: true, thinkingBudget: 1024 } },
            contents: [
              { role: "user", parts: [{ text: "Tell me a joke!" }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "Two elephants fall off a cliff. Boom! Boom!" }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("Two elephants fall off a cliff. Boom! Boom!") }
    end

    context "with thinking: { effort: 'high' } option" do
      subject(:completion) { described_class.process!(prompt, client:, model:, thinking: { effort: "high" }) }

      let(:prompt) { "Tell me a joke!" }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { thinkingConfig: { includeThoughts: true, thinkingLevel: "HIGH" } },
            contents: [
              { role: "user", parts: [{ text: "Tell me a joke!" }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "Two elephants fall off a cliff. Boom! Boom!" }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("Two elephants fall off a cliff. Boom! Boom!") }
    end

    context "with thinking: { effort: 'medium' } option" do
      subject(:completion) { described_class.process!(prompt, client:, model:, thinking: { effort: "medium" }) }

      let(:prompt) { "Tell me a joke!" }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { thinkingConfig: { includeThoughts: true, thinkingLevel: "MEDIUM" } },
            contents: [
              { role: "user", parts: [{ text: "Tell me a joke!" }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "Two elephants fall off a cliff. Boom! Boom!" }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("Two elephants fall off a cliff. Boom! Boom!") }
    end

    context "with thinking: { effort: 'xhigh' } option" do
      subject(:completion) { described_class.process!(prompt, client:, model:, thinking: { effort: "xhigh" }) }

      let(:prompt) { "Tell me a joke!" }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { thinkingConfig: { includeThoughts: true, thinkingLevel: "XHIGH" } },
            contents: [
              { role: "user", parts: [{ text: "Tell me a joke!" }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "Two elephants fall off a cliff. Boom! Boom!" }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("Two elephants fall off a cliff. Boom! Boom!") }
    end

    context "with thinking: { effort: 'minimal' } option" do
      subject(:completion) { described_class.process!(prompt, client:, model:, thinking: { effort: "minimal" }) }

      let(:prompt) { "Tell me a joke!" }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { thinkingConfig: { includeThoughts: true, thinkingLevel: "MINIMAL" } },
            contents: [
              { role: "user", parts: [{ text: "Tell me a joke!" }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "Two elephants fall off a cliff. Boom! Boom!" }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("Two elephants fall off a cliff. Boom! Boom!") }
    end

    context "with thinking: { effort: nil } option" do
      subject(:completion) { described_class.process!(prompt, client:, model:, thinking: { effort: nil }) }

      let(:prompt) { "Tell me a joke!" }

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            generationConfig: { thinkingConfig: { includeThoughts: true } },
            contents: [
              { role: "user", parts: [{ text: "Tell me a joke!" }] },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "Two elephants fall off a cliff. Boom! Boom!" }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("Two elephants fall off a cliff. Boom! Boom!") }
    end

    context "when using files / URLs" do
      let(:io) { Tempfile.new }

      let(:prompt) do
        OmniAI::Chat::Prompt.build do |prompt|
          prompt.user do |message|
            message.text("What are these photos of?")
            message.url("https://localhost/cat.jpg", "image/jpeg")
            message.url("https://localhost/dog.jpg", "image/jpeg")
            message.file(io, "image/jpeg")
          end
        end
      end

      before do
        stub_request(:post, "https://generativelanguage.googleapis.com/v1beta/models/#{model}:generateContent?key=...")
          .with(body: {
            contents: [
              {
                role: "user",
                parts: [
                  { text: "What are these photos of?" },
                  { fileData: { mimeType: "image/jpeg", fileUri: "https://localhost/cat.jpg" } },
                  { fileData: { mimeType: "image/jpeg", fileUri: "https://localhost/dog.jpg" } },
                  { inlineData: { mimeType: "image/jpeg", data: "" } },
                ],
              },
            ],
          })
          .to_return_json(body: {
            candidates: [{
              content: {
                role: "assistant",
                parts: [{ text: "They are a photo of a cat and a photo of a dog." }],
              },
            }],
          })
      end

      it { expect(completion.text).to eql("They are a photo of a cat and a photo of a dog.") }
    end
  end
end
