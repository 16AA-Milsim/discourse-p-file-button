import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import didInsert from "@ember/render-modifiers/modifiers/did-insert";
import { service } from "@ember/service";
import DButton from "discourse/components/d-button";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import DiscourseURL from "discourse/lib/url";
import { i18n } from "discourse-i18n";
import PFileTopicPickerModal from "./modal/p-file-topic-picker";

export default class PFileButton extends Component {
  @service dialog;
  @service modal;

  @tracked loading = false;

  get userId() {
    return this.args.user?.id;
  }

  get isManageButton() {
    return this.args.manage === true;
  }

  get buttonLabel() {
    if (this.isManageButton) {
      return "discourse_p_file_button.manage_button_label";
    }

    return "discourse_p_file_button.button_label";
  }

  get buttonIcon() {
    return this.isManageButton ? "wrench" : "id-card";
  }

  assignTopic = async ({ topicReference, navigate = false, closeModal = false } = {}) => {
    if (!topicReference) {
      return;
    }

    try {
      const response = await ajax("/admin/p-file-button/assign.json", {
        type: "POST",
        data: {
          user_id: this.userId,
          topic_reference: topicReference,
        },
      });

      if (closeModal) {
        this.modal.close();
      }

      if (navigate) {
        this.navigateTo(response?.topic);
      }

      return response?.topic;
    } catch (error) {
      this.handleAjaxError(error);
      throw error;
    }
  };

  clearAssignment = async () => {
    try {
      await ajax("/admin/p-file-button/assign.json", {
        type: "DELETE",
        data: {
          user_id: this.userId,
        },
      });
    } catch (error) {
      this.handleAjaxError(error);
      throw error;
    }
  };

  handleAjaxError(error) {
    if (error?.jqXHR?.status === 422) {
      const errors =
        error.jqXHR.responseJSON?.errors || error.jqXHR.responseJSON?.error;

      this.dialog.alert(
        Array.isArray(errors) ? errors.join("\n") : errors?.toString()
      );
    } else {
      popupAjaxError(error);
    }
  }

  @action
  async handleClick() {
    if (this.loading) {
      return;
    }

    if (!this.userId) {
      this.dialog.alert(i18n("discourse_p_file_button.settings_required"));
      return;
    }

    this.loading = true;

    try {
      const response = await ajax("/admin/p-file-button/lookup.json", {
        data: {
          user_id: this.userId,
          manage: this.isManageButton ? "true" : undefined,
        },
      });

      const matches = response?.matches || [];
      const target = response?.target;
      const storedTopic = response?.stored_topic;
      const suggested = response?.suggested;

      if (!this.isManageButton && storedTopic) {
        this.navigateTo(storedTopic);
        return;
      }

      if (!this.isManageButton && !suggested && matches.length === 1) {
        await this.assignTopic({
          topicReference: matches[0].id,
          navigate: true,
        });
        return;
      }

      if (!this.isManageButton && matches.length === 0 && !storedTopic) {
        this.dialog.alert(
          i18n("discourse_p_file_button.no_match", {
            name: target || "",
          })
        );
        return;
      }

      this.modal.show(PFileTopicPickerModal, {
        model: {
          matches,
          target,
          truncated: response?.truncated,
          limit: response?.limit,
          storedTopic,
          assign: this.assignTopic,
          clearAssignment: this.clearAssignment,
          onSelect: this.navigateTo,
          manageMode: this.isManageButton,
          userName: this.args.user?.username,
          suggested,
        },
      });
    } catch (error) {
      this.handleAjaxError(error);
    } finally {
      this.loading = false;
    }
  }

  @action
  navigateTo(match) {
    if (!match?.url) {
      return;
    }

    DiscourseURL.routeTo(match.url);
  }

  @action
  positionButton(element) {
    if (!element) {
      return;
    }

    const adminControls = element.closest(".user-controls");
    if (adminControls) {
      if (this.isManageButton) {
        const primaryButton = adminControls.querySelector(
          ".p-file-button[data-p-file-role='primary']"
        );

        if (primaryButton) {
          primaryButton.after(element);
          return;
        }
      }

      const profileButton = adminControls.querySelector("a.btn");

      if (profileButton) {
        profileButton.after(element);
      } else {
        adminControls.prepend(element);
      }

      return;
    }

    const profileLi = element.closest(".p-file-profile-control");
    const controlsList = element.closest(".controls ul");

    if (profileLi && controlsList) {
      controlsList.querySelectorAll(".p-file-profile-control").forEach((li) => {
        if (li !== profileLi) {
          li.remove();
        }
      });

      const adminButton = controlsList.querySelector("a.user-admin");

      if (adminButton) {
        controlsList.insertBefore(profileLi, adminButton.closest("li"));
      } else {
        controlsList.prepend(profileLi);
      }
    }
  }

  <template>
    <DButton
      @action={{this.handleClick}}
      @icon={{this.buttonIcon}}
      @label={{this.buttonLabel}}
      @isLoading={{this.loading}}
      @disabled={{this.loading}}
      class="btn-default p-file-button"
      data-p-file-role={{if this.isManageButton "manage" "primary"}}
      {{didInsert this.positionButton}}
    />
  </template>
}
