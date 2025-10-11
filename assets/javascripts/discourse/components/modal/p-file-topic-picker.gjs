import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { Input } from "@ember/component";
import { on } from "@ember/modifier";
import DButton from "discourse/components/d-button";
import DModal from "discourse/components/d-modal";
import DModalCancel from "discourse/components/d-modal-cancel";
import { i18n } from "discourse-i18n";

export default class PFileTopicPickerModal extends Component {
  @service dialog;
  on = on;

  @tracked customReference = "";
  @tracked saving = false;
  @tracked storedTopic = this.args.model.storedTopic;

  get matches() {
    return this.args.model.matches || [];
  }

  get targetName() {
    return this.args.model.target;
  }

  get truncated() {
    return !!this.args.model.truncated;
  }

  get limit() {
    return this.args.model.limit;
  }

  get hasStoredTopic() {
    return !!this.storedTopic;
  }

  get manageMode() {
    return !!this.args.model.manageMode;
  }

  get promptKey() {
    return this.manageMode
      ? "discourse_p_file_button.manage_menu_prompt"
      : "discourse_p_file_button.menu_prompt";
  }

  get storedTopicLabel() {
    if (!this.storedTopic) {
      return;
    }

    if (this.storedTopic.category_path) {
      return `${this.storedTopic.title} — ${this.storedTopic.category_path}`;
    }

    return this.storedTopic.title;
  }

  optionLabel(match) {
    if (!match) {
      return;
    }

    if (match.category_path) {
      return `${match.title} — ${match.category_path}`;
    }

    return match.title;
  }

  @action
  async selectTopic(match) {
    if (!match) {
      return;
    }

    this.saving = true;

    try {
      const topic = await this.args.model.assign({
        topicReference: match.id,
        navigate: !this.manageMode,
        closeModal: true,
      });

      if (this.manageMode) {
        this.storedTopic = topic;
      }
    } finally {
      this.saving = false;
    }
  }

  @action
  openStored() {
    if (!this.storedTopic) {
      return;
    }

    this.args.model.onSelect?.(this.storedTopic);
    this.args.closeModal();
  }

  @action
  async clearStored() {
    this.saving = true;

    try {
      await this.args.model.clearAssignment();
      this.storedTopic = null;
    } finally {
      this.saving = false;
    }
  }

  @action
  updateCustomReference(event) {
    this.customReference = event?.target?.value ?? "";
  }

  @action
  async assignManual(event) {
    event?.preventDefault?.();

    const reference = this.customReference?.trim();

    if (!reference) {
      this.dialog.alert(i18n("discourse_p_file_button.manual_missing"));
      return;
    }

    this.saving = true;

    try {
      const topic = await this.args.model.assign({
        topicReference: reference,
        navigate: !this.manageMode,
        closeModal: true,
      });

      if (this.manageMode) {
        this.storedTopic = topic;
      }
      this.customReference = "";
    } finally {
      this.saving = false;
    }
  }

  <template>
    <DModal
      @title={{i18n
        (if this.manageMode
          "discourse_p_file_button.manage_modal_title"
          "discourse_p_file_button.button_label"
        )
      }}
      @closeModal={{@closeModal}}
      class="p-file-topic-picker-modal"
    >
      <:body>
        <p class="p-file-topic-picker-modal__prompt">
          {{i18n this.promptKey name=this.targetName}}
        </p>

        {{#if this.hasStoredTopic}}
          <section class="p-file-topic-picker-modal__stored">
            <div class="p-file-topic-picker-modal__stored-details">
              <div class="p-file-topic-picker-modal__stored-label">
                {{i18n "discourse_p_file_button.current_assignment"}}
              </div>
              <div class="p-file-topic-picker-modal__option-title">
                {{this.storedTopic.title}}
              </div>
              {{#if this.storedTopic.category_path}}
                <div class="p-file-topic-picker-modal__option-path">
                  {{this.storedTopic.category_path}}
                </div>
              {{/if}}
            </div>
            <div class="p-file-topic-picker-modal__stored-actions">
              <DButton
                @action={{this.openStored}}
                @label="discourse_p_file_button.open_assigned"
                class="btn-primary btn-small"
              />
              <DButton
                @action={{this.clearStored}}
                @label="discourse_p_file_button.clear_assignment"
                class="btn-danger btn-small"
                @disabled={{this.saving}}
              />
            </div>
          </section>
        {{/if}}

        {{#if this.matches.length}}
          <div class="p-file-topic-picker-modal__options">
            {{#each this.matches as |match|}}
              <DButton
                @action={{fn this.selectTopic match}}
                @translatedAriaLabel={{this.optionLabel match}}
                class="btn-primary btn-small p-file-topic-picker-modal__option"
                @disabled={{this.saving}}
              >
                <span class="p-file-topic-picker-modal__option-title">
                  {{match.title}}
                </span>
                {{#if match.category_path}}
                  <span class="p-file-topic-picker-modal__option-path">
                    {{match.category_path}}
                  </span>
                {{/if}}
              </DButton>
            {{/each}}
          </div>
        {{else}}
          <p class="p-file-topic-picker-modal__no-results">
            {{i18n "discourse_p_file_button.no_match" name=this.targetName}}
          </p>
        {{/if}}

        {{#if this.truncated}}
          <p class="p-file-topic-picker-modal__truncated">
            {{i18n "discourse_p_file_button.truncated_notice" count=this.limit}}
          </p>
        {{/if}}

        <form
          class="p-file-topic-picker-modal__manual"
          {{this.on "submit" this.assignManual}}
        >
          <label for="p-file-topic-reference">
            {{i18n "discourse_p_file_button.manual_prompt"}}
          </label>
          <Input
            id="p-file-topic-reference"
            @value={{this.customReference}}
            {{this.on "input" this.updateCustomReference}}
            placeholder={{i18n "discourse_p_file_button.manual_placeholder"}}
          />
          <DButton
            type="submit"
            @label="discourse_p_file_button.manual_submit"
            class="btn-primary"
            @disabled={{this.saving}}
          />
        </form>
      </:body>
      <:footer>
        <DModalCancel @close={{@closeModal}} />
      </:footer>
    </DModal>
  </template>
}
