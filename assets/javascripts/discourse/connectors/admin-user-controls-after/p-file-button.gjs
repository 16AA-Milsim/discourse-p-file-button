import Component from "@glimmer/component";
import PFileButton from "discourse/plugins/discourse-p-file-button/discourse/components/p-file-button";

export default class AdminUserControlsAfterPFileButton extends Component {
  static shouldRender(_args, { currentUser, siteSettings }) {
    return siteSettings.p_file_button_enabled && currentUser?.admin;
  }

  get user() {
    return this.args.model;
  }

  <template>
    <PFileButton @user={{this.user}} />
    <PFileButton @user={{this.user}} @manage={{true}} />
  </template>
}
